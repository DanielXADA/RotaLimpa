import 'dart:io';
import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'package:coleta_gps/features/tracking/data/repositories/sqlite_tracking_session_store.dart';
import 'package:coleta_gps/features/tracking/presentation/cubit/tracking_state.dart';
import 'session_validation_fixture.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final path = '${await getDatabasesPath()}/rotalimpa_session_validation.db';
  final store = SqliteTrackingSessionStore(
    ownerUid: 'local-session-validation',
    databasePath: path,
  );
  final gps = SessionFixtureGps();
  final cubit = SessionFixtureCubit(store, gps)..seed();
  try {
    final before = await store.load('local-session');
    if (before == null) {
      await collectSessionFixture(cubit, gps);
      if (cubit.state.pontosGpsRegistrados != 2 ||
          cubit.state.distanciaTotalMetros < 100) {
        throw StateError('Progresso não gravado');
      }
      debugPrint('SESSION_DEVICE_SAVED:points=2,paused=true');
      runApp(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: Text(
                'Teste local de retomada\nColeta e 2 posições salvas\nAguardando encerramento do processo',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      );
    } else {
      if (!await cubit.recuperarSessaoSalva() ||
          gps.isRunning ||
          cubit.state.status != TrackingStatus.paused ||
          cubit.state.pontosGpsRegistrados != 2 ||
          cubit.state.inicioRota!.toIso8601String() !=
              before.snapshot['start'] ||
          cubit.state.progresso != before.snapshot['progress']) {
        throw StateError('Recuperação inconsistente');
      }
      debugPrint(
        'SESSION_DEVICE_RECOVERED:points=2,paused=true,start=preserved,progress=preserved',
      );
      await cubit.iniciarRastreamento();
      gps.point(-1.452);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await cubit.pausarRastreamento();
      if ((await store.load('local-session'))!.points.length != 3) {
        throw StateError('Retomada perdeu histórico');
      }
      debugPrint('SESSION_DEVICE_CONFIRMED:points=3,history=preserved');
      await cubit.close();
      await gps.controller.close();
      await store.close();
      await File(path).delete();
      runApp(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: Text(
                'Retomada aprovada\nProgresso e horário recuperados\nGPS reabriu pausado\nHistórico preservado: 2 + 1 posições\nNenhum Firebase ou GPS real utilizado',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      );
    }
  } catch (error, stack) {
    debugPrint('SESSION_DEVICE_FAILED:$error\n$stack');
    runApp(
      MaterialApp(
        home: Scaffold(body: Center(child: Text('Falha: $error'))),
      ),
    );
  }
}
