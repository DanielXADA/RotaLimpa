import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/services/offline_sync_queue.dart';
import '../../domain/models/telemetry_point.dart';
import '../../domain/models/vehicle_telemetry.dart';
import '../../domain/repositories/i_tracking_repository.dart';

class TrackingRepository implements ITrackingRepository {
  final FirebaseFirestore _firestore;
  final IOfflineSyncQueue _offlineQueue;

  static const String _colecaoVeiculosAtivos = 'veiculos_ativos';
  static const String _colecaoHistorico = 'historico_rotas';

  TrackingRepository({
    FirebaseFirestore? firestore,
    IOfflineSyncQueue? offlineQueue,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _offlineQueue = offlineQueue ?? InMemoryOfflineSyncQueue();

  @override
  Future<void> atualizarPosicaoAtiva(VehicleTelemetry telemetria) async {
    try {
      await _firestore
          .collection(_colecaoVeiculosAtivos)
          .doc(telemetria.veiculoId)
          .set(telemetria.toMap(), SetOptions(merge: true));
    } catch (_) {
      // Se falhar a conexão com a rede, enfileira o ponto para sincronização offline
      await enfileirarPingOffline(
        OfflinePing(
          id: '${telemetria.veiculoId}_${DateTime.now().millisecondsSinceEpoch}',
          rotaId: telemetria.rotaId,
          veiculoId: telemetria.veiculoId,
          latitude: telemetria.latitude,
          longitude: telemetria.longitude,
          speed: telemetria.speed,
          heading: telemetria.heading,
          timestamp: telemetria.ultimaAtualizacao,
        ),
      );
    }
  }

  @override
  Future<void> removerVeiculoAtivo(String veiculoId) async {
    try {
      await _firestore
          .collection(_colecaoVeiculosAtivos)
          .doc(veiculoId)
          .delete();
    } catch (e) {
      // Falha silenciosa de limpeza de documento ativo se offline
    }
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
    final dados = {
      'rotaId': rotaId,
      'motoristaEmail': motoristaEmail,
      'veiculoId': veiculoId,
      'inicio': inicio.toIso8601String(),
      'fim': fim.toIso8601String(),
      'totalPontos': pontos.length,
      'pontos': pontos.map((p) => p.toMap()).toList(),
      'criadoEm': FieldValue.serverTimestamp(),
    };

    await _firestore.collection(_colecaoHistorico).add(dados);
  }

  @override
  Future<void> enfileirarPingOffline(OfflinePing ping) async {
    await _offlineQueue.enqueue(ping);
  }

  @override
  Future<int> sincronizarPingsOffline() async {
    final pings = await _offlineQueue.getPendingPings();
    if (pings.isEmpty) return 0;

    final batch = _firestore.batch();
    final idsSincronizados = <String>[];

    for (final ping in pings) {
      final docRef = _firestore
          .collection('telemetria_pings')
          .doc(ping.id);

      batch.set(docRef, ping.toMap());
      idsSincronizados.add(ping.id);
    }

    try {
      await batch.commit();
      await _offlineQueue.removePings(idsSincronizados);
      return idsSincronizados.length;
    } catch (_) {
      return 0;
    }
  }

  @override
  Future<int> get pingsOfflinePendentes => _offlineQueue.pendingCount;
}
