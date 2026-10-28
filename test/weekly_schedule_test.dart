import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:coleta_gps/models/collection_route_model.dart';
import 'package:coleta_gps/services/route_service.dart';
import 'package:coleta_gps/features/tracking/data/repositories/sqlite_tracking_session_store.dart';
import 'package:coleta_gps/features/tracking/data/repositories/tracking_session_store.dart';
import 'package:coleta_gps/features/tracking/presentation/cubit/tracking_cubit.dart';
import 'package:coleta_gps/features/tracking/presentation/cubit/tracking_state.dart';
import '../tool/session_validation_fixture.dart';

Map<String, dynamic> template({
  String turno = 'Manhã',
  List<int> dias = const [1, 3, 5],
}) => {
  'id': 'weekly',
  'bairro': 'São Brás',
  'dia': 'Escala semanal',
  'tempoEstimado': '3h',
  'motorista': 'Motorista',
  'emailMotorista': 'local@example.com',
  'veiculo': 'Teste local',
  'turno': turno,
  'diasSemana': dias,
  'pontos': [
    {'latitude': -1.45, 'longitude': -48.49},
    {'latitude': -1.451, 'longitude': -48.49},
  ],
};
void main() {
  test(
    'São Brás segue terça quinta sábado sem horário fixo e mantém sessão antiga',
    () {
      final r = CollectionRouteModel.fromMap({
        ...template(dias: [2, 4, 6]),
        'horarioVariavel': true,
      });
      expect(r.disponivelEm(DateTime(2026, 10, 3)), true);
      expect(r.disponivelEm(DateTime(2026, 10, 4)), false);
      expect(r.disponivelEm(DateTime(2026, 10, 6)), true);
      expect(r.descricaoData, 'Terça, Quinta, Sábado');
      expect(r.toMap()['horarioVariavel'], true);
      final old = CollectionRouteModel.fromMap(
        template()..remove('diasSemana'),
      );
      expect(r.toAssignmentMap(), old.toMap());
    },
  );
  test('escala repete nos dias corretos e respeita cancelamento', () {
    final r = CollectionRouteModel.fromMap(template());
    expect(r.disponivelEm(DateTime(2026, 10, 5)), true);
    expect(r.disponivelEm(DateTime(2026, 10, 6)), false);
    expect(r.disponivelEm(DateTime(2026, 10, 12)), true);
    expect(
      CollectionRouteModel.fromMap({
        ...template(),
        'status': 'Cancelada',
      }).disponivelEm(DateTime(2026, 10, 5)),
      false,
    );
  });
  test('calendário atravessa ano sem deslocar os dias da semana', () {
    final r = CollectionRouteModel.fromMap(template(dias: [1, 7]));
    expect(r.ocorrenciasNaSemana(DateTime(2027, 1, 1)), [
      DateTime(2026, 12, 28),
      DateTime(2027, 1, 3),
    ]);
    expect(r.descricaoData, 'Segunda, Domingo');
    expect(CollectionRouteModel.fromMap(r.toMap()).diasSemana, [1, 7]);
  });
  test('cadastro rejeita dias, turno e data recorrente conflitantes', () {
    for (final patch in [
      {
        'diasSemana': [0],
      },
      {
        'diasSemana': [8],
      },
      {
        'diasSemana': [1, 1],
      },
      {'diasSemana': []},
      {
        'diasSemana': ['1'],
      },
      {'turno': 'inventado'},
      {'dataColeta': '2026-10-05'},
    ]) {
      expect(
        () => CollectionRouteModel.fromMap({...template(), ...patch}),
        throwsFormatException,
      );
    }
  });
  test('UID definido não aceita outra conta com o mesmo email', () {
    final r = CollectionRouteModel.fromMap({
      ...template(),
      'motoristaUid': 'driver',
    });
    expect(r.pertenceAoMotorista('local@example.com', uid: 'other'), false);
    expect(r.pertenceAoMotorista('local@example.com'), false);
    expect(r.pertenceAoMotorista('novo@example.com', uid: 'driver'), true);
    expect(
      () => CollectionRouteModel.fromMap({...template(), 'motoristaUid': ''}),
      throwsFormatException,
    );
  });
  test('rotas de hoje priorizam escala e ordenam turnos', () {
    final night = CollectionRouteModel.fromMap(
      template(turno: 'Noite', dias: [1]),
    );
    final morning = CollectionRouteModel.fromMap({
      ...template(dias: [1]),
      'id': 'morning',
    });
    final legacy = CollectionRouteModel.fromMap(
      {...template(), 'id': 'legacy'}..remove('diasSemana'),
    );
    expect(
      RouteService.selecionarRotaDoDia(
        [legacy, night, morning],
        'local@example.com',
        DateTime(2026, 10, 5),
      )?.id,
      'morning',
    );
  });
  group('sessão de outro dia', () {
    sqfliteFfiInit();
    late Directory dir;
    late SqliteTrackingSessionStore store;
    late SessionFixtureGps gps;
    late TrackingCubit cubit;
    setUp(() async {
      dir = await Directory.systemTemp.createTemp('rotalimpa-calendar-');
      store = SqliteTrackingSessionStore(
        ownerUid: 'driver',
        factory: databaseFactoryFfi,
        databasePath: '${dir.path}/session.db',
      );
      gps = SessionFixtureGps();
      cubit = TrackingCubit(
        repository: SessionFixtureRepository(),
        locationService: gps,
        sessionStore: store,
      );
    });
    tearDown(() async {
      await cubit.close();
      await gps.controller.close();
      await store.close();
      await dir.delete(recursive: true);
    });
    Future<CollectionRouteModel> saved(bool completed) async {
      final r = CollectionRouteModel.fromMap(
        template(dias: [1, 2, 3, 4, 5, 6, 7]),
      );
      final old = DateTime.now().subtract(const Duration(days: 1));
      await store.save(
        r.id,
        TrackingSession(
          snapshot: {
            'version': 1,
            'assignment': jsonEncode(r.toAssignmentMap()),
            'email': r.emailMotorista,
            'vehicle': r.veiculo,
            'route': [
              [-1.45, -48.49],
              [-1.451, -48.49],
            ],
            'validated': [false, false],
            'lastValidated': -1,
            'progress': 0,
            'distance': 0,
            'pointCount': 0,
            'start': old.toIso8601String(),
            'end': completed ? old.toIso8601String() : null,
            'position': [-1.45, -48.49],
            'heading': 0,
            'deviated': false,
            'completed': completed,
            'finalization': completed
                ? {
                    'id': 'old-receipt',
                    'dataFinalizacao': old.toIso8601String(),
                  }
                : null,
          },
          points: [],
        ),
      );
      return r;
    }

    test(
      'coleta anterior incompleta é recuperada mas não retoma GPS hoje',
      () async {
        final r = await saved(false);
        await cubit.inicializarRota(rotaModel: r);
        expect(cubit.state.status, TrackingStatus.paused);
        await Future<void>.delayed(const Duration(milliseconds: 30));
        await cubit.iniciarRastreamento();
        expect(gps.isRunning, false);
        expect(cubit.state.errorMessage, contains('outro dia'));
        expect(await store.load(r.id), isNotNull);
      },
    );
    test(
      'coleta anterior confirmada é arquivada antes de preparar outro dia',
      () async {
        final r = await saved(true);
        await cubit.inicializarRota(rotaModel: r);
        expect(await store.load(r.id), isNull);
        expect(cubit.state.inicioRota, isNull);
        expect(gps.isRunning, false);
        await store.close();
        final db = await databaseFactoryFfi.openDatabase(
          '${dir.path}/session.db',
        );
        final archived = await db.query('completed_sessions');
        expect(archived.single['operation_id'], 'old-receipt');
        await db.close();
      },
    );
  });
}
