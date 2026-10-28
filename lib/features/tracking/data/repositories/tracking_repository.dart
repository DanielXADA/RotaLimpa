import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../../../../core/services/offline_sync_queue.dart';
import '../../../../core/services/sqlite_offline_sync_queue.dart';
import '../../../../core/services/offline_queue_synchronizer.dart';
import '../../domain/models/telemetry_point.dart';
import '../../domain/models/vehicle_telemetry.dart';
import '../../domain/models/finalization_request.dart';
import '../../domain/repositories/i_tracking_repository.dart';

class TrackingRepository implements ITrackingRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  late final String _ownerUid;
  late final IOfflineSyncQueue _offlineQueue;
  late final OfflineQueueSynchronizer _synchronizer;
  Future<void>? _activeSend;
  VehicleTelemetry? _latestActive;
  Object? _activeError;
  Object? _syncError;

  TrackingRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    IOfflineSyncQueue? offlineQueue,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _auth = auth ?? FirebaseAuth.instance {
    _ownerUid = _auth.currentUser?.uid ?? '';
    final nativeSqlite =
        !kIsWeb &&
        [
          TargetPlatform.android,
          TargetPlatform.iOS,
          TargetPlatform.macOS,
        ].contains(defaultTargetPlatform);
    _offlineQueue =
        offlineQueue ??
        (nativeSqlite && _ownerUid.isNotEmpty
            ? SqliteOfflineSyncQueue(ownerUid: _ownerUid)
            : InMemoryOfflineSyncQueue());
    _synchronizer = OfflineQueueSynchronizer(
      queue: _offlineQueue,
      canSynchronize: () => _ownsSession,
      sendBatch: (pings) async {
        _requireSession();
        final batch = _firestore.batch();
        for (final ping in pings) {
          batch.set(_firestore.collection('telemetria_pings').doc(ping.id), {
            ...ping.toMap(),
            'motoristaUid': _ownerUid,
          });
        }
        await batch.commit();
      },
    );
  }

  @override
  Future<void> finalizarOperacao(FinalizationRequest request) async {
    _requireSession();
    final activeSend = _activeSend;
    _latestActive = null;
    await activeSend?.timeout(const Duration(seconds: 12));
    _requireSession();
    await _firestore.waitForPendingWrites().timeout(
      const Duration(seconds: 12),
    );
    _requireSession();
    final globalRef = _firestore
        .collection('historico_rotas')
        .doc('${_ownerUid}_${request.history.id}');
    final personalRef = _firestore
        .collection('usuarios')
        .doc(_ownerUid)
        .collection('historico_rotas')
        .doc(request.history.id);
    final activeRef = _firestore
        .collection('veiculos_ativos')
        .doc(request.history.veiculo);
    await _firestore.runTransaction((txn) async {
      _requireSession();
      final global = await txn.get(globalRef);
      final personal = await txn.get(personalRef);
      if (global.exists) {
        final payload = Map<String, dynamic>.from(global.data()!)
          ..remove('criadoEm')
          ..remove('motoristaUid');
        if (canonicalFinalization(payload) !=
            canonicalFinalization(request.operationalData)) {
          throw StateError(
            'Identificador de coleta já confirmado com conteúdo diferente.',
          );
        }
        // O registro global é o recibo imutável. Não recria histórico apagado pelo titular.
        return;
      }
      if (personal.exists &&
          canonicalFinalization(personal.data()) !=
              canonicalFinalization(request.personalData)) {
        throw StateError('Histórico pessoal incompatível com a coleta salva.');
      }
      final active = await txn.get(activeRef);
      final execution = request.execution;
      Map<String, dynamic>? completedExecution;
      if (execution != null) {
        final daily = await txn.get(_firestore.doc(execution.path));
        final lock = await txn.get(_firestore.doc(execution.lockPath));
        if (!daily.exists ||
            daily.data()?['sessaoId'] != execution.sessionId ||
            daily.data()?['motoristaUid'] != _ownerUid ||
            lock.data()?['sessaoId'] != execution.sessionId ||
            daily.data()?['status'] == 'concluido') {
          throw StateError(
            'A execução diária não corresponde ao encerramento salvo. Solicite revisão.',
          );
        }
        completedExecution = {
          ...daily.data()!,
          'status': 'concluido',
          'reciboId': '${_ownerUid}_${request.history.id}',
          'atualizadoEm': FieldValue.serverTimestamp(),
        };
      }
      if (!personal.exists) txn.set(personalRef, request.personalData);
      txn.set(globalRef, {
        ...request.operationalData,
        'motoristaUid': _ownerUid,
        'criadoEm': FieldValue.serverTimestamp(),
      });
      if (execution != null && completedExecution != null) {
        txn.set(_firestore.doc(execution.path), completedExecution);
        txn.set(_firestore.doc(execution.lockPath), completedExecution);
        if (completedExecution['caminhaoId'] != null) {
          txn.set(
            _firestore.doc(
              'caminhoes_operacao/${completedExecution['caminhaoId']}',
            ),
            completedExecution,
          );
        }
      }
      if (active.exists) {
        final data = active.data()!;
        final updated = DateTime.tryParse(
          data['ultimaAtualizacao'] as String? ?? '',
        );
        if ((data['motoristaUid'] == _ownerUid ||
                (data['motoristaUid'] == null &&
                    data['motoristaEmail'] == request.motoristaEmail)) &&
            data['rotaId'] == request.history.rotaId &&
            updated != null &&
            !updated.isAfter(request.history.dataFinalizacao)) {
          txn.delete(activeRef);
        }
      }
    });
    _requireSession();
  }

  bool get _ownsSession =>
      _ownerUid.isNotEmpty && _auth.currentUser?.uid == _ownerUid;
  void _requireSession() {
    if (!_ownsSession) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        code: 'unauthenticated',
        message: 'Entre na conta que registrou estas posições.',
      );
    }
  }

  bool _accessDenied(Object? error) =>
      error is FirebaseException &&
      ['permission-denied', 'unauthenticated'].contains(error.code);

  @override
  Future<void> atualizarPosicaoAtiva(VehicleTelemetry telemetria) async {
    _requireSession();
    // Nunca aguarda rede antes de guardar o ponto. ID estável em todo reenvio.
    await _offlineQueue.enqueue(
      OfflinePing(
        id: '${_ownerUid}_${telemetria.rotaId}_${telemetria.ultimaAtualizacao.microsecondsSinceEpoch}',
        rotaId: telemetria.rotaId,
        veiculoId: telemetria.veiculoId,
        latitude: telemetria.latitude,
        longitude: telemetria.longitude,
        speed: telemetria.speed,
        heading: telemetria.heading,
        timestamp: telemetria.ultimaAtualizacao,
      ),
    );
    _latestActive = telemetria;
    _sendActive();
    unawaited(
      sincronizarPingsOffline().then<void>(
        (_) {},
        onError: (Object error) {
          _syncError = error;
        },
      ),
    );
    if (_accessDenied(_activeError) || _accessDenied(_syncError)) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        code: 'permission-denied',
        message:
            'O servidor negou o envio. As posições continuam salvas no aparelho.',
      );
    }
  }

  void _sendActive() {
    final latest = _latestActive;
    if (_activeSend != null || latest == null || !_ownsSession) return;
    _activeSend = _firestore
        .collection('veiculos_ativos')
        .doc(latest.veiculoId)
        .set({
          ...latest.toMap(),
          'motoristaUid': _ownerUid,
        }, SetOptions(merge: true))
        .then<void>(
          (_) {
            _activeError = null;
          },
          onError: (Object error) {
            _activeError = error;
          },
        )
        .whenComplete(() {
          _activeSend = null;
          if (_latestActive != latest && !_accessDenied(_activeError)) {
            _sendActive();
          }
        });
  }

  @override
  Future<void> removerVeiculoAtivo(String veiculoId) async {
    _requireSession();
    // Confirma o envio anterior antes de apagar, sem mascarar erro de acesso.
    final activeSend = _activeSend;
    _latestActive = null;
    await activeSend?.timeout(const Duration(seconds: 12));
    _requireSession();
    await _firestore
        .collection('veiculos_ativos')
        .doc(veiculoId)
        .delete()
        .timeout(const Duration(seconds: 12));
    _latestActive = null;
  }

  @override
  Future<void> salvarHistoricoOperacao({
    required String rotaId,
    required String motoristaEmail,
    required String veiculoId,
    required List<TelemetryPoint> pontos,
    required DateTime inicio,
    required DateTime fim,
  }) async {
    _requireSession();
    await _firestore.collection('historico_rotas').add({
      'rotaId': rotaId,
      'motoristaEmail': motoristaEmail,
      'motoristaUid': _ownerUid,
      'veiculoId': veiculoId,
      'inicio': inicio.toIso8601String(),
      'fim': fim.toIso8601String(),
      'totalPontos': pontos.length,
      'pontos': pontos.map((p) => p.toMap()).toList(),
      'criadoEm': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> enfileirarPingOffline(OfflinePing ping) async {
    _requireSession();
    await _offlineQueue.enqueue(ping);
  }

  @override
  Future<int> sincronizarPingsOffline() async {
    _requireSession();
    try {
      final count = await _synchronizer.synchronize();
      _syncError = null;
      return count;
    } catch (error) {
      _syncError = error;
      rethrow;
    }
  }

  @override
  Future<int> get pingsOfflinePendentes async {
    _requireSession();
    return _offlineQueue.pendingCount;
  }
}
