import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:coleta_gps/features/tracking/domain/models/finalization_request.dart';
import 'package:coleta_gps/features/tracking/data/repositories/tracking_session_store.dart';
import 'package:coleta_gps/features/tracking/data/repositories/sqlite_tracking_session_store.dart';
import 'package:coleta_gps/features/tracking/presentation/cubit/tracking_cubit.dart';
import 'package:coleta_gps/features/tracking/presentation/cubit/tracking_state.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../tool/session_validation_fixture.dart';

class AtomicFixtureRepository extends SessionFixtureRepository {
  final confirmed = <String, String>{};
  final requests = <FinalizationRequest>[];
  bool offline = false, loseAck = false;
  int pending = 0;
  Completer<void>? gate;
  @override
  Future<int> get pingsOfflinePendentes async => pending;
  @override
  Future<int> sincronizarPingsOffline() async {
    if (offline) throw TimeoutException('Sem conexão');
    final count = pending;
    pending = 0;
    return count;
  }

  @override
  Future<void> finalizarOperacao(FinalizationRequest request) async {
    requests.add(request);
    if (offline) throw TimeoutException('Sem conexão');
    if (gate != null) await gate!.future;
    final data = canonicalFinalization(request.operationalData);
    if (confirmed.containsKey(request.history.id) &&
        confirmed[request.history.id] != data) {
      throw StateError('Conteúdo alterado');
    }
    confirmed[request.history.id] = data;
    if (loseAck) {
      loseAck = false;
      throw TimeoutException('Confirmação perdida');
    }
  }
}

class FinalizationFixtureCubit extends TrackingCubit {
  FinalizationFixtureCubit(
    AtomicFixtureRepository repo,
    SessionFixtureGps gps,
    TrackingSessionStore store,
  ) : super(repository: repo, locationService: gps, sessionStore: store);
  void seed() => emit(
    const TrackingState(
      motoristaEmail: 'local@example.com',
      veiculo: 'Teste local',
      rotaId: 'local-session',
      rotaDetalhada: [LatLng(-1.45, -48.49), LatLng(-1.451, -48.49)],
      pontosConcluidos: [false, false],
      posicaoAtual: LatLng(-1.45, -48.49),
    ),
  );
}

class FailureStore implements TrackingSessionStore {
  final TrackingSessionStore delegate;
  bool failRequest = false, failConfirmation = false;
  FailureStore(this.delegate);
  @override
  Future<TrackingSession?> load(String routeId) => delegate.load(routeId);
  @override
  Future<void> save(String routeId, TrackingSession session) async {
    if ((failRequest && session.snapshot['finalization'] != null) ||
        (failConfirmation && session.snapshot['completed'] == true)) {
      throw StateError('Armazenamento indisponível');
    }
    await delegate.save(routeId, session);
  }
}

void main() {
  sqfliteFfiInit();
  late Directory dir;
  late SqliteTrackingSessionStore store;
  final cubits = <TrackingCubit>[];
  final gpsList = <SessionFixtureGps>[];
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('rotalimpa-finalize-');
    store = SqliteTrackingSessionStore(
      ownerUid: 'driver',
      factory: databaseFactoryFfi,
      databasePath: '${dir.path}/sessions.db',
    );
  });
  tearDown(() async {
    for (final c in cubits) {
      if (!c.isClosed) await c.close();
    }
    cubits.clear();
    for (final g in gpsList) {
      await g.controller.close();
    }
    gpsList.clear();
    await store.close();
    await dir.delete(recursive: true);
  });
  FinalizationFixtureCubit make(
    AtomicFixtureRepository repo, {
    TrackingSessionStore? storage,
  }) {
    final gps = SessionFixtureGps();
    gpsList.add(gps);
    final c = FinalizationFixtureCubit(repo, gps, storage ?? store)..seed();
    cubits.add(c);
    return c;
  }

  test(
    'duas coletas consecutivas preservam recibos distintos e recuperação',
    () async {
      final repo = AtomicFixtureRepository();
      final first = make(repo);
      await first.iniciarRastreamento();
      gpsList.last.point(-1.45);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await first.finalizarRota();
      final oldId = repo.requests.single.history.id;
      await first.prepararNovaColeta();
      expect(first.state.status, TrackingStatus.initial);
      expect(first.state.inicioRota, isNull);
      expect(first.state.progresso, 0);
      expect(await store.load('local-session'), isNull);
      await first.close();
      final second = make(repo);
      expect(await second.recuperarSessaoSalva(), isFalse);
      await second.iniciarRastreamento();
      await second.finalizarRota();
      expect(repo.confirmed.length, 2);
      expect(repo.requests.last.history.id, isNot(oldId));
      await store.close();
      final db = await databaseFactoryFfi.openDatabase(
        '${dir.path}/sessions.db',
      );
      final archived = await db.query('completed_sessions');
      expect(archived.length, 1);
      expect(archived.single['operation_id'], oldId);
      expect(archived.single['points'], contains('latitude'));
      await db.close();
    },
  );
  test('pedido sem confirmação não permite substituir a sessão', () async {
    final repo = AtomicFixtureRepository()..offline = true;
    final cubit = make(repo);
    await cubit.iniciarRastreamento();
    await cubit.finalizarRota();
    final before = (await store.load('local-session'))!.snapshot;
    await cubit.prepararNovaColeta();
    expect(cubit.state.finalizacaoPendente, isTrue);
    expect((await store.load('local-session'))!.snapshot, before);
    await expectLater(store.prepareNext('local-session'), throwsStateError);
    expect((await store.load('local-session'))!.snapshot, before);
  });
  test('confirmação após reenvio limpa aviso anterior de falha', () async {
    final repo = AtomicFixtureRepository()..loseAck = true;
    final cubit = make(repo);
    await cubit.iniciarRastreamento();
    await cubit.finalizarRota();
    expect(cubit.state.syncErrorMessage, isNotNull);
    await cubit.finalizarRota();
    expect(cubit.state.status, TrackingStatus.completed);
    expect(cubit.state.syncErrorMessage, isNull);
    expect(repo.confirmed.length, 1);
  });
  test(
    'encerramento offline sobrevive ao reinício e mantém ID, fim e tempo',
    () async {
      final repo = AtomicFixtureRepository()..offline = true;
      final first = make(repo);
      await first.iniciarRastreamento();
      gpsList.last.point(-1.45);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await first.finalizarRota();
      expect(first.state.finalizacaoPendente, isTrue);
      expect(first.state.status, isNot(TrackingStatus.completed));
      final saved =
          (await store.load('local-session'))!.snapshot['finalization'] as Map;
      expect(saved['id'], repo.requests.single.history.id);
      await first.close();
      await store.close();
      final next = make(repo);
      expect(await next.recuperarSessaoSalva(), isTrue);
      await next.iniciarRastreamento();
      expect(gpsList.last.isRunning, isFalse);
      await next.simularPercurso();
      expect(next.state.isSimulando, isFalse);
      repo.offline = false;
      await next.finalizarRota();
      expect(repo.confirmed.length, 1);
      expect(repo.requests.last.history.id, saved['id']);
      expect(
        repo.requests.last.history.dataFinalizacao.toIso8601String(),
        saved['dataFinalizacao'],
      );
      expect(repo.requests.last.history.tempoReal, saved['tempoReal']);
      expect(next.state.status, TrackingStatus.completed);
      expect(
        (await store.load('local-session'))!.snapshot['completed'],
        isTrue,
      );
    },
  );
  test(
    'servidor confirma mas resposta perdida; reabertura não duplica histórico',
    () async {
      final repo = AtomicFixtureRepository()..loseAck = true;
      final first = make(repo);
      await first.iniciarRastreamento();
      gpsList.last.point(-1.45);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await first.finalizarRota();
      expect(repo.confirmed.length, 1);
      expect(first.state.finalizacaoPendente, isTrue);
      await first.close();
      await store.close();
      final next = make(repo);
      await next.recuperarSessaoSalva();
      await next.finalizarRota();
      expect(repo.requests.length, 2);
      expect(repo.confirmed.length, 1);
      expect(next.state.status, TrackingStatus.completed);
    },
  );
  test(
    'pedido é salvo antes de aguardar posições e confirmado quando rede volta',
    () async {
      final repo = AtomicFixtureRepository()
        ..pending = 2
        ..offline = true;
      final first = make(repo);
      await first.iniciarRastreamento();
      gpsList.last.point(-1.45);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await first.finalizarRota();
      expect(repo.requests, isEmpty);
      expect(
        (await store.load('local-session'))!.snapshot['finalization'],
        isNotNull,
      );
      repo.offline = false;
      await first.atualizarSincronizacao();
      expect(repo.pending, 0);
      expect(first.state.status, TrackingStatus.completed);
      expect(repo.confirmed.length, 1);
    },
  );
  test(
    'falha em guardar pedido não grava servidor nem anuncia encerramento salvo',
    () async {
      final repo = AtomicFixtureRepository();
      final bad = FailureStore(store);
      final first = make(repo, storage: bad);
      await first.iniciarRastreamento();
      bad.failRequest = true;
      await first.finalizarRota();
      expect(repo.requests, isEmpty);
      expect(first.state.finalizacaoPendente, isFalse);
      expect(first.state.errorMessage, contains('armazenamento'));
      expect(
        (await store.load('local-session'))!.snapshot['finalization'],
        isNull,
      );
    },
  );
  test(
    'falha na confirmação local após commit permite repetir mesmo recibo',
    () async {
      final repo = AtomicFixtureRepository();
      final bad = FailureStore(store)..failConfirmation = true;
      final first = make(repo, storage: bad);
      await first.iniciarRastreamento();
      await first.finalizarRota();
      expect(repo.confirmed.length, 1);
      expect(first.state.finalizacaoPendente, isTrue);
      await first.close();
      await store.close();
      final next = make(repo);
      await next.recuperarSessaoSalva();
      await next.finalizarRota();
      expect(repo.confirmed.length, 1);
      expect(next.state.status, TrackingStatus.completed);
    },
  );
  test('toques concorrentes confirmam uma única operação', () async {
    final repo = AtomicFixtureRepository()..gate = Completer<void>();
    final first = make(repo);
    await first.iniciarRastreamento();
    gpsList.last.point(-1.45);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    final attempt = first.finalizarRota();
    while (repo.requests.isEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    await first.finalizarRota();
    expect(repo.requests.length, 1);
    repo.gate!.complete();
    await attempt;
    expect(repo.confirmed.length, 1);
    expect(first.state.status, TrackingStatus.completed);
  });
}
