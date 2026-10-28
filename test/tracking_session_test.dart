import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:coleta_gps/features/tracking/data/repositories/sqlite_tracking_session_store.dart';
import 'package:coleta_gps/features/tracking/data/repositories/tracking_session_store.dart';
import 'package:coleta_gps/features/tracking/presentation/cubit/tracking_state.dart';
import '../tool/session_validation_fixture.dart';

class FailingSessionStore implements TrackingSessionStore {
  @override
  Future<TrackingSession?> load(String routeId) async => null;
  @override
  Future<void> save(String routeId, TrackingSession session) async =>
      throw StateError('Disco cheio');
}

void main() {
  sqfliteFfiInit();
  late Directory dir;
  final stores = <SqliteTrackingSessionStore>[];
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('rotalimpa-session-');
  });
  tearDown(() async {
    for (final s in stores) {
      await s.close();
    }
    stores.clear();
    await dir.delete(recursive: true);
  });
  SqliteTrackingSessionStore store(String uid) {
    final s = SqliteTrackingSessionStore(
      ownerUid: uid,
      factory: databaseFactoryFfi,
      databasePath: '${dir.path}/session.db',
    );
    stores.add(s);
    return s;
  }

  test('início sem ponto GPS já está persistido para retomada', () async {
    final own = store('driver');
    final gps = SessionFixtureGps();
    final cubit = SessionFixtureCubit(own, gps)..seed();
    await cubit.iniciarRastreamento();
    final saved = (await own.load('local-session'))!;
    expect(saved.snapshot['start'], cubit.state.inicioRota!.toIso8601String());
    expect(saved.points, isEmpty);
    await cubit.close();
    await gps.controller.close();
  });
  test('falha ao salvar início pausa GPS e informa armazenamento', () async {
    final gps = SessionFixtureGps();
    final cubit = SessionFixtureCubit(FailingSessionStore(), gps)..seed();
    await cubit.iniciarRastreamento();
    expect(gps.isRunning, isFalse);
    expect(cubit.state.status, TrackingStatus.paused);
    expect(cubit.state.errorMessage, contains('armazenamento'));
    await cubit.close();
    await gps.controller.close();
  });
  test(
    'reinício recupera progresso, geometria, distância, início e histórico; GPS fica pausado',
    () async {
      final firstStore = store('driver');
      final gps = SessionFixtureGps();
      final first = SessionFixtureCubit(firstStore, gps)..seed();
      await collectSessionFixture(first, gps);
      final before = first.state;
      expect(before.pontosGpsRegistrados, 2);
      expect(before.distanciaTotalMetros, greaterThan(100));
      await first.close();
      await gps.controller.close();
      await firstStore.close();
      final secondStore = store('driver');
      final secondGps = SessionFixtureGps();
      final second = SessionFixtureCubit(secondStore, secondGps)..seed();
      expect(await second.recuperarSessaoSalva(), isTrue);
      expect(second.state.progresso, before.progresso);
      expect(second.state.pontosConcluidos, before.pontosConcluidos);
      expect(second.state.rotaDetalhada, before.rotaDetalhada);
      expect(second.state.inicioRota, before.inicioRota);
      expect(second.state.distanciaTotalMetros, before.distanciaTotalMetros);
      expect(second.state.status, TrackingStatus.paused);
      expect(secondGps.isRunning, isFalse);
      await second.iniciarRastreamento();
      secondGps.point(-1.452);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await second.pausarRastreamento();
      expect(second.state.inicioRota, before.inicioRota);
      expect(second.state.pontosGpsRegistrados, 3);
      // Primeiro GPS ao retomar não conta salto por deslocamento fora do app.
      expect(second.state.distanciaTotalMetros, before.distanciaTotalMetros);
      expect((await secondStore.load('local-session'))!.points.length, 3);
      await second.close();
      await secondGps.controller.close();
    },
  );
  test('troca de conta e outra rota não recuperam a sessão alheia', () async {
    final own = store('driver');
    await own.save(
      'route-a',
      TrackingSession(snapshot: {'value': 1}, points: []),
    );
    expect(await store('other').load('route-a'), isNull);
    expect(await own.load('route-b'), isNull);
  });
  test(
    'alteração de atribuição preserva sessão e impede recuperação silenciosa',
    () async {
      final own = store('driver');
      final gps = SessionFixtureGps();
      final first = SessionFixtureCubit(own, gps)..seed();
      await collectSessionFixture(first, gps);
      await first.close();
      final nextGps = SessionFixtureGps();
      final next = SessionFixtureCubit(own, nextGps)
        ..seed(email: 'other@example.com');
      await expectLater(next.recuperarSessaoSalva(), throwsStateError);
      expect((await own.load('local-session'))!.points.length, 2);
      await next.close();
      await nextGps.controller.close();
      await gps.controller.close();
    },
  );
  test('simulação não substitui nem apaga coleta real salva', () async {
    final own = store('driver');
    final gps = SessionFixtureGps();
    final cubit = SessionFixtureCubit(own, gps)..seed();
    await collectSessionFixture(cubit, gps);
    await cubit.simularPercurso();
    expect(cubit.state.isSimulando, isFalse);
    expect(cubit.state.errorMessage, contains('Finalize'));
    expect((await own.load('local-session'))!.points.length, 2);
    await cubit.close();
    await gps.controller.close();
  });
  test('GPS de teste não persiste sessão de coleta real', () async {
    final own = store('driver');
    final gps = SessionFixtureGps();
    final cubit = SessionFixtureCubit(own, gps, gpsTeste: true)..seed();
    await collectSessionFixture(cubit, gps);
    expect(await own.load('local-session'), isNull);
    await cubit.close();
    await gps.controller.close();
  });
  test('snapshot e pontos não retrocedem em gravação inconsistente', () async {
    final own = store('driver');
    final gps = SessionFixtureGps();
    final cubit = SessionFixtureCubit(own, gps)..seed();
    await collectSessionFixture(cubit, gps);
    final before = (await own.load('local-session'))!;
    await expectLater(
      own.save(
        'local-session',
        TrackingSession(snapshot: {'invalid': true}, points: []),
      ),
      throwsStateError,
    );
    final after = (await own.load('local-session'))!;
    expect(after.snapshot, before.snapshot);
    expect(after.points, before.points);
    await cubit.close();
    await gps.controller.close();
  });
}
