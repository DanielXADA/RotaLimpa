import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:coleta_gps/models/collection_route_model.dart';
import 'package:coleta_gps/models/schedule_progress.dart';
import 'package:coleta_gps/services/schedule_progress_service.dart';
import 'package:coleta_gps/features/tracking/data/repositories/sqlite_tracking_session_store.dart';
import 'package:coleta_gps/features/tracking/data/repositories/tracking_session_store.dart';

const route = CollectionRouteModel(
  id: 'r',
  dia: 'Hoje',
  bairro: 'São Brás',
  tempoEstimado: '3h',
  motorista: 'Motorista',
  emailMotorista: 'a@test.com',
  veiculo: '05',
  turno: 'Manhã',
);
final day = DateTime(2026, 10, 4);
Map<String, dynamic> snapshot({
  double progress = .4,
  bool completed = false,
  DateTime? start,
  bool receipt = false,
}) => {
  'version': 1,
  'assignment': jsonEncode(route.toAssignmentMap()),
  'vehicle': route.veiculo,
  'email': route.emailMotorista,
  'start': (start ?? DateTime(2026, 10, 4, 8)).toIso8601String(),
  'progress': progress,
  'completed': completed,
  'finalization': receipt ? {'id': 'receipt', 'rotaId': route.id} : null,
};
Map<String, dynamic> row(Map<String, dynamic> s, {bool active = true}) => {
  'routeId': 'r',
  'active': active,
  'snapshot': s,
};
void main() {
  test(
    'encerramento parcial conta atendimento sem fingir percurso completo',
    () {
      final complete = StageProgress.paraEtapa(route, day, [
        row(snapshot(progress: 1, completed: true, receipt: true)),
      ]);
      final partial = StageProgress.paraEtapa(route, day, [
        row(snapshot(progress: .4, completed: true, receipt: true)),
      ]);
      final summary = ScheduleProgress([
        complete,
        partial,
        const StageProgress(StageProgressStatus.notStarted),
      ]);
      expect(summary.encerradas, 2);
      expect(summary.parciais, 1);
      expect(summary.fracaoEncerradas, 2 / 3);
      expect(partial.progress, .4);
      expect(complete.status, StageProgressStatus.completed);
    },
  );
  test('100% sem confirmação não encerra atendimento', () {
    final p = StageProgress.paraEtapa(route, day, [
      row(snapshot(progress: 1, receipt: true)),
    ]);
    expect(p.status, StageProgressStatus.waitingConfirmation);
    expect(p.encerrada, false);
  });
  test(
    'arquivo anterior não aparece hoje e sessão anterior permanece pendente',
    () {
      final old = DateTime(2026, 10, 3, 8);
      expect(
        StageProgress.paraEtapa(route, day, [
          row(
            snapshot(start: old, completed: true, receipt: true),
            active: false,
          ),
        ]).status,
        StageProgressStatus.notStarted,
      );
      expect(
        StageProgress.paraEtapa(route, day, [row(snapshot(start: old))]).status,
        StageProgressStatus.previousPending,
      );
    },
  );
  test(
    'reabertura mais recente substitui o atendimento encerrado do mesmo dia',
    () {
      final p = StageProgress.paraEtapa(route, day, [
        row(snapshot(completed: true, receipt: true), active: false),
        row(snapshot(start: DateTime(2026, 10, 4, 10), progress: .1)),
      ]);
      expect(p.status, StageProgressStatus.paused);
      expect(p.progress, .1);
    },
  );
  test('mudança de atribuição ou recibo inválido exige revisão', () {
    final changed = snapshot()..['assignment'] = 'other';
    expect(
      StageProgress.paraEtapa(route, day, [row(changed)]).status,
      StageProgressStatus.needsReview,
    );
    expect(
      StageProgress.paraEtapa(route, day, [
        row(snapshot(completed: true)),
      ]).status,
      StageProgressStatus.needsReview,
    );
  });
  test('falha de armazenamento não vira progresso zero', () async {
    final service = ScheduleProgressService(
      loader: (_, ids, date) async => throw StateError('disk'),
    );
    expect(
      (await service.carregar([route], 'uid', day))['r']!.status,
      StageProgressStatus.unavailable,
    );
  });
  test('consulta SQLite isola UID, inclui arquivo e preserva sessão', () async {
    sqfliteFfiInit();
    final dir = await Directory.systemTemp.createTemp('rotalimpa-progress-');
    final path = '${dir.path}/sessions.db';
    SqliteTrackingSessionStore store(String uid) => SqliteTrackingSessionStore(
      ownerUid: uid,
      factory: databaseFactoryFfi,
      databasePath: path,
    );
    final a = store('a');
    try {
      await a.save(
        'r',
        TrackingSession(
          snapshot: snapshot(completed: true, receipt: true),
          points: [],
        ),
      );
      await a.prepareNext('r');
      await a.save(
        'r',
        TrackingSession(
          snapshot: snapshot(start: DateTime(2026, 10, 4, 10)),
          points: [],
        ),
      );
      final rows = await a.readProgressSnapshots({'r'}, day);
      expect(rows.length, 2);
      expect(rows.where((r) => r['active'] == true).length, 1);
      expect((await a.load('r'))!.snapshot['completed'], false);
      final b = store('b');
      expect(await b.readProgressSnapshots({'r'}, day), isEmpty);
      expect(await a.readProgressSnapshots({'other'}, day), isEmpty);
    } finally {
      await a.close();
      await dir.delete(recursive: true);
    }
  });
  test('base sem arquivo funciona e não mistura datas históricas', () async {
    sqfliteFfiInit();
    final dir = await Directory.systemTemp.createTemp('rotalimpa-progress-');
    final a = SqliteTrackingSessionStore(
      ownerUid: 'a',
      factory: databaseFactoryFfi,
      databasePath: '${dir.path}/sessions.db',
    );
    try {
      expect(await a.readProgressSnapshots({'r'}, day), isEmpty);
      await a.save(
        'r',
        TrackingSession(
          snapshot: snapshot(
            start: DateTime(2026, 9, 1),
            completed: true,
            receipt: true,
          ),
          points: [],
        ),
      );
      await a.prepareNext('r');
      expect(await a.readProgressSnapshots({'r'}, day), isEmpty);
    } finally {
      await a.close();
      await dir.delete(recursive: true);
    }
  });
}
