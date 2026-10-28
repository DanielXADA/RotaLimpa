import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:coleta_gps/models/collection_route_model.dart';
import 'package:coleta_gps/models/route_point_model.dart';
import 'package:coleta_gps/features/tracking/domain/models/daily_execution.dart';
import 'package:coleta_gps/features/tracking/domain/models/finalization_request.dart';
import 'package:coleta_gps/features/tracking/data/repositories/tracking_session_store.dart';
import 'package:coleta_gps/features/tracking/presentation/cubit/tracking_cubit.dart';
import 'package:coleta_gps/features/tracking/presentation/cubit/tracking_state.dart';
import 'dart:convert';
import '../tool/session_validation_fixture.dart';

const route = CollectionRouteModel(
  id: 'r1',
  escalaId: 's1',
  dia: 'Coleta',
  bairro: 'Bairro',
  tempoEstimado: '2h',
  motorista: 'Motorista',
  emailMotorista: 'driver@example.com',
  motoristaUid: 'driver',
  veiculo: 'EXEC-A1B2C3D4E5F60708',
  turno: 'Manhã',
  diasSemana: [1, 2, 3, 4, 5, 6, 7],
  pontos: [
    RoutePointModel(latitude: -1.45, longitude: -48.49),
    RoutePointModel(latitude: -1.451, longitude: -48.49),
  ],
);

class MemoryStore implements TrackingSessionStore {
  TrackingSession? value;
  bool fail = false;
  @override
  Future<TrackingSession?> load(String id) async => value;
  @override
  Future<void> save(String id, TrackingSession data) async {
    if (fail) throw StateError('Disco cheio');
    value = data;
  }
}

class Coordinator implements DailyExecutionCoordinator {
  final changes = StreamController<bool>.broadcast();
  final starts = <DailyExecution>[], pauses = <DailyExecution>[];
  Completer<void>? gate;
  bool denied = false;
  @override
  Future<void> start(DailyExecution execution) async {
    starts.add(execution);
    await gate?.future;
    if (denied) throw StateError('Escala indisponível');
  }

  @override
  Future<void> pause(DailyExecution execution) async {
    pauses.add(execution);
  }

  @override
  Stream<bool> authorization(CollectionRouteModel route) => changes.stream;
}

class Repository extends SessionFixtureRepository {
  final finalized = <FinalizationRequest>[];
  @override
  Future<void> finalizarOperacao(FinalizationRequest r) async {
    finalized.add(r);
  }
}

void main() {
  late MemoryStore store;
  late Coordinator coordinator;
  late SessionFixtureGps gps;
  late TrackingCubit cubit;
  late Repository repo;
  setUp(() async {
    store = MemoryStore();
    coordinator = Coordinator();
    gps = SessionFixtureGps();
    repo = Repository();
    final start = DateTime.now().subtract(const Duration(minutes: 1));
    store.value = TrackingSession(
      snapshot: {
        'version': 1,
        'assignment': jsonEncode(route.toAssignmentMap()),
        'email': route.emailMotorista,
        'vehicle': route.veiculo,
        'route': [
          [-1.45, -48.49],
          [-1.451, -48.49],
        ],
        'validated': [false, false],
        'lastValidated': -1,
        'progress': 0,
        'distance': 0,
        'pointCount': 0,
        'start': start.toIso8601String(),
        'position': [-1.45, -48.49],
        'heading': 0,
        'deviated': false,
        'completed': false,
        'dailyReserved': false,
      },
      points: [],
    );
    cubit = TrackingCubit(
      repository: repo,
      locationService: gps,
      sessionStore: store,
      executionCoordinator: coordinator,
    );
    await cubit.inicializarRota(rotaModel: route);
  });
  tearDown(() async {
    await cubit.close();
    await gps.controller.close();
    await coordinator.changes.close();
  });
  test('dia operacional é Belém e não o fuso configurado no aparelho', () {
    expect(
      DailyExecution(
        route: route,
        start: DateTime.utc(2026, 10, 24, 2, 59),
      ).day,
      '2026-10-23',
    );
    expect(
      DailyExecution(route: route, start: DateTime.utc(2026, 10, 24, 3)).day,
      '2026-10-24',
    );
  });
  test('GPS aguarda confirmação e identidade já está salva', () async {
    coordinator.gate = Completer<void>();
    final pending = cubit.iniciarRastreamento();
    await Future<void>.delayed(Duration.zero);
    expect(gps.isRunning, false);
    expect(cubit.state.iniciando, true);
    expect(coordinator.starts.length, 1);
    expect(
      store.value!.snapshot['start'],
      coordinator.starts.single.start.toIso8601String(),
    );
    coordinator.gate!.complete();
    await pending;
    expect(gps.isRunning, true);
    expect(store.value!.snapshot['dailyReserved'], true);
  });
  test('duplo toque mantém uma única solicitação de início', () async {
    coordinator.gate = Completer<void>();
    final a = cubit.iniciarRastreamento(), b = cubit.iniciarRastreamento();
    await Future<void>.delayed(Duration.zero);
    expect(coordinator.starts.length, 1);
    coordinator.gate!.complete();
    await Future.wait([a, b]);
  });
  test('negação deixa GPS parado e preserva coleta local', () async {
    coordinator.denied = true;
    await cubit.iniciarRastreamento();
    expect(gps.isRunning, false);
    expect(cubit.state.errorMessage, contains('Escala indisponível'));
    expect(store.value, isNotNull);
  });
  test('falha de armazenamento impede reservar e ligar GPS', () async {
    store.fail = true;
    await cubit.iniciarRastreamento();
    expect(coordinator.starts, isEmpty);
    expect(gps.isRunning, false);
    store.fail = false;
  });
  test(
    'revogação interrompe GPS e impede retomada sem perder pontos',
    () async {
      await cubit.iniciarRastreamento();
      gps.point(-1.45);
      await Future<void>.delayed(const Duration(milliseconds: 30));
      final before = cubit.state.pontosGpsRegistrados;
      coordinator.changes.add(false);
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(gps.isRunning, false);
      expect(cubit.state.autorizacaoRevogada, true);
      expect(cubit.state.pontosGpsRegistrados, before);
      final count = coordinator.starts.length;
      await cubit.iniciarRastreamento();
      expect(coordinator.starts.length, count);
      expect(store.value!.points.length, before);
    },
  );
  test('pausa mantém a mesma execução na retomada', () async {
    await cubit.iniciarRastreamento();
    await cubit.pausarRastreamento();
    await cubit.iniciarRastreamento();
    expect(coordinator.starts.map((e) => e.sessionId).toSet().length, 1);
    expect(coordinator.pauses, isNotEmpty);
  });
  test(
    'encerramento carrega a execução reservada para a transação do histórico',
    () async {
      await cubit.iniciarRastreamento();
      await cubit.finalizarRota();
      expect(cubit.state.status, TrackingStatus.completed);
      expect(
        repo.finalized.single.execution!.sessionId,
        coordinator.starts.single.sessionId,
      );
    },
  );
  test(
    'início negado não permite registrar um encerramento sem reserva',
    () async {
      coordinator.denied = true;
      await cubit.iniciarRastreamento();
      await cubit.finalizarRota();
      expect(repo.finalized, isEmpty);
    },
  );
}
