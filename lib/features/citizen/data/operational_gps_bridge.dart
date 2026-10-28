import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../tracking/domain/models/telemetry_point.dart';
import '../domain/collection_approach.dart';
import '../domain/ordered_collection_progress.dart';
import 'operational_collection_link.dart';
import 'approved_collection_publisher.dart';
import 'collection_execution_publisher.dart';

/// Ativado somente no APK de validação instalado no emulador.
///
/// Builds normais mantêm o bloqueio de posições fornecidas por aplicativos de
/// localização simulada.
const bool _allowMockGpsAlertValidation = bool.fromEnvironment(
  'ROTALIMPA_ALLOW_MOCK_GPS_ALERTS',
);

void _validationLog(String message, [Object? error]) {
  if (_allowMockGpsAlertValidation) {
    // ignore: avoid_print
    print('RL_ALERT: $message${error == null ? '' : ' | $error'}');
  }
}

bool blocksPublicGpsPublication({
  required bool simulatedOperation,
  required bool mockedGps,
  bool allowMockGpsValidation = _allowMockGpsAlertValidation,
}) => simulatedOperation || (mockedGps && !allowMockGpsValidation);

/// Mantém somente a posição atual; não enfileira leituras para envio posterior.
class OperationalGpsBridge {
  OperationalGpsBridge({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : db = firestore ?? FirebaseFirestore.instance,
      auth = auth ?? FirebaseAuth.instance;
  final FirebaseFirestore db;
  final FirebaseAuth auth;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _subscription;
  OperationalCollectionLink? _link;
  CitizenTruckSample? _last;
  Future<void>? _pending;
  Future<void>? _executionPending;
  String? _executionSessionId;
  DateTime? _sent;
  int _generation = 0;
  bool _active = false;
  bool _finished = false;
  final _progress = OrderedCollectionProgress();
  Future<void> bind(String routeId) async {
    await stop();
    _generation++;
    await _subscription?.cancel();
    _link = null;
    _last = null;
    _progress.reset();
    _sent = null;
    _routeId = routeId;
    _executionSessionId = null;
    _finished = false;
    final generation = _generation;
    _subscription = db
        .collection('vinculos_acompanhamento')
        .doc(routeId)
        .snapshots(includeMetadataChanges: true)
        .listen(
          (s) {
            if (generation != _generation) return;
            _link = null;
            try {
              if (s.metadata.isFromCache ||
                  s.metadata.hasPendingWrites ||
                  !s.exists) {
                return;
              }
              final link = OperationalCollectionLink.fromMap(s.data()!);
              if (link.routeId == routeId) {
                _link = link;
                _validationLog('Vínculo operacional carregado para $routeId.');
              }
            } catch (error) {
              _link = null;
              _validationLog('Vínculo operacional inválido.', error);
            }
          },
          onError: (Object error) {
            _link = null;
            _validationLog('Falha ao carregar vínculo operacional.', error);
          },
        );
  }

  void resume() => _active = true;

  Future<OperationalCollectionLink?> _loadLink() async {
    if (_link != null) return _link;
    final routeId = _routeId;
    final generation = _generation;
    if (routeId == null) return null;
    try {
      final snapshot = await db
          .collection('vinculos_acompanhamento')
          .doc(routeId)
          .get(const GetOptions(source: Source.server));
      if (!snapshot.exists) return null;
      final candidate = OperationalCollectionLink.fromMap(snapshot.data()!);
      if (generation != _generation ||
          _routeId != routeId ||
          candidate.routeId != routeId) {
        return null;
      }
      _link = candidate;
      return candidate;
    } catch (error) {
      _validationLog('Falha ao carregar vínculo para iniciar execução.', error);
      return null;
    }
  }

  String? _routeId;

  Future<void> start(
    String sessionId, {
    required bool simulatedOperation,
  }) async {
    if (simulatedOperation || sessionId.isEmpty) return;
    if (_finished && _executionSessionId == sessionId) return;
    _finished = false;
    _active = true;
    final link = await _loadLink();
    if (link == null || !link.available(DateTime.now())) return;
    final resumingSameSession = _executionSessionId == sessionId;
    final generation = _generation;
    final publisher = CollectionExecutionPublisher(firestore: db);
    _executionPending =
        (resumingSameSession
                ? publisher.resume(
                    publicId: link.publicId,
                    sessionId: sessionId,
                  )
                : publisher.start(
                    publicId: link.publicId,
                    sessionId: sessionId,
                    revision: link.revision,
                  ))
            .then((_) {
              if (generation == _generation) _executionSessionId = sessionId;
              _validationLog('Início público da execução enviado.');
            })
            .catchError((Object error) {
              _validationLog('Falha ao publicar início da execução.', error);
            })
            .whenComplete(() => _executionPending = null);
    await _executionPending;
  }

  void accept(
    TelemetryPoint point,
    String sessionId, {
    required bool simulatedOperation,
    required bool mockedGps,
  }) {
    if (blocksPublicGpsPublication(
          simulatedOperation: simulatedOperation,
          mockedGps: mockedGps,
        ) ||
        !_active ||
        _pending != null) {
      return;
    }
    final now = DateTime.now(), link = _link;
    if (link == null) {
      _validationLog('Posição ignorada: vínculo ainda não carregado.');
      return;
    }
    if (!link.available(now) || sessionId.isEmpty) {
      _validationLog('Posição ignorada: vínculo indisponível nesta sessão.');
      return;
    }
    if (_sent != null && now.difference(_sent!) < const Duration(seconds: 5)) {
      return;
    }
    final location = _progress.accept(link.matcher, point, now, sessionId);
    if (location == null) {
      _validationLog(
        'Posição sem trecho inequívoco (precisão ${point.accuracy.toStringAsFixed(1)} m).',
      );
      return;
    }
    final sample = CitizenTruckSample(
      location: location,
      sessionId: sessionId,
      collecting: true,
    );
    _sent = now;
    _last = sample;
    _pending = ApprovedCollectionPublisher(firestore: db)
        .publish(link.publicId, sample, CollectionPublicationStatus.collecting)
        .then((_) => _validationLog('Posição pública enviada.'))
        .catchError((Object error) {
          _validationLog('Falha ao publicar posição pública.', error);
        })
        .whenComplete(() => _pending = null);
  }

  Future<void> stop() async {
    _active = false;
    if (_finished) return;
    await _pending;
    final link = _link, last = _last;
    final executionSessionId = _executionSessionId;
    await _executionPending;
    if (link != null &&
        executionSessionId != null &&
        link.available(DateTime.now())) {
      try {
        await CollectionExecutionPublisher(
          firestore: db,
        ).pause(publicId: link.publicId, sessionId: executionSessionId);
      } catch (_) {
        /* O evento ativo também expira por tempo. */
      }
    }
    if (link == null || last == null || !link.available(DateTime.now())) return;
    try {
      await ApprovedCollectionPublisher(firestore: db).publish(
        link.publicId,
        CitizenTruckSample(
          location: last.location,
          sessionId: last.sessionId,
          collecting: false,
        ),
        CollectionPublicationStatus.paused,
      );
    } catch (_) {
      /* O leitor também expira amostras em 30 segundos. */
    }
  }

  /// Called only after the operational receipt was confirmed. Never infers that
  /// a resident's pickup was served from the driver's conclusion alone.
  Future<void> finish(String sessionId) async {
    _active = false;
    _finished = true;
    await _pending;
    await _executionPending;
    _executionSessionId = sessionId;
    final link = await _loadLink();
    if (link == null || !link.available(DateTime.now())) return;
    try {
      await CollectionExecutionPublisher(
        firestore: db,
      ).finish(publicId: link.publicId, sessionId: sessionId);
    } catch (error) {
      _validationLog(
        'Encerramento operacional confirmado; evento público ainda não atualizado.',
        error,
      );
    }
  }

  Future<void> dispose() async {
    await stop();
    _generation++;
    await _subscription?.cancel();
  }
}
