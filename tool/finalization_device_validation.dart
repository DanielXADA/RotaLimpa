// Teste Android isolado: conta demo, Firebase local e bancos SQLite exclusivos.
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:sqflite/sqflite.dart';
import 'package:coleta_gps/core/services/sqlite_offline_sync_queue.dart';
import 'package:coleta_gps/features/tracking/data/repositories/tracking_repository.dart';
import 'package:coleta_gps/features/tracking/data/repositories/sqlite_tracking_session_store.dart';
import 'package:coleta_gps/features/tracking/domain/models/finalization_request.dart';
import 'package:coleta_gps/models/route_history_model.dart';
import 'package:coleta_gps/features/tracking/presentation/cubit/tracking_cubit.dart';
import 'package:coleta_gps/features/tracking/presentation/cubit/tracking_state.dart';
import 'session_validation_fixture.dart';

class DeviceFinalizationCubit extends TrackingCubit {
  DeviceFinalizationCubit(
    TrackingRepository repo,
    SqliteTrackingSessionStore store,
    SessionFixtureGps gps,
  ) : super(repository: repo, sessionStore: store, locationService: gps);
  void seed() => emit(
    const TrackingState(
      rotaId: 'offline-validation-route',
      motoristaEmail: 'offline-validation@example.com',
      veiculo: 'Veículo de teste',
      rotaDetalhada: [LatLng(-1.45, -48.49), LatLng(-1.451, -48.49)],
      pontosConcluidos: [false, false],
      posicaoAtual: LatLng(-1.45, -48.49),
    ),
  );
}

void showResult(String message) => runApp(
  MaterialApp(
    home: Scaffold(
      body: Center(child: Text(message, textAlign: TextAlign.center)),
    ),
  ),
);
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final app = await Firebase.initializeApp(
      name: 'finalization-validation',
      options: const FirebaseOptions(
        apiKey: 'fake-api-key-offline-validation',
        appId: '1:1234567890:android:finalizationvalidation',
        messagingSenderId: '1234567890',
        projectId: 'demo-rotalimpa-security',
      ),
    );
    final auth = FirebaseAuth.instanceFor(app: app);
    await auth.useAuthEmulator('127.0.0.1', 9095);
    await auth.signInWithEmailAndPassword(
      email: 'offline-validation@example.com',
      password: 'SomenteTesteLocal123',
    );
    final cloud = FirebaseFirestore.instanceFor(app: app);
    cloud.useFirestoreEmulator('127.0.0.1', 8085);
    await cloud.disableNetwork();
    final path =
        '${await getDatabasesPath()}/rotalimpa_finalization_validation.db';
    final outboxPath =
        '${await getDatabasesPath()}/rotalimpa_finalization_pings_validation.db';
    final store = SqliteTrackingSessionStore(
      ownerUid: auth.currentUser!.uid,
      databasePath: path,
    );
    final outbox = SqliteOfflineSyncQueue(
      ownerUid: auth.currentUser!.uid,
      databasePath: outboxPath,
    );
    final repo = TrackingRepository(
      auth: auth,
      firestore: cloud,
      offlineQueue: outbox,
    );
    final gps = SessionFixtureGps();
    final cubit = DeviceFinalizationCubit(repo, store, gps)..seed();
    final saved = await store.load('offline-validation-route');
    if (saved == null) {
      await cubit.iniciarRastreamento();
      gps.point(-1.45);
      await Future<void>.delayed(const Duration(seconds: 6));
      gps.point(-1.451);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await cubit.finalizarRota();
      if (!cubit.state.finalizacaoPendente || await outbox.pendingCount != 2) {
        throw StateError('Pedido offline não ficou salvo');
      }
      debugPrint('FINALIZATION_DEVICE_SAVED:pending=2,request=durable');
      showResult(
        'Encerramento salvo sem rede\n2 posições pendentes\nAguardando encerramento do processo',
      );
    } else {
      await cubit.recuperarSessaoSalva();
      if (!cubit.state.finalizacaoPendente || gps.isRunning) {
        throw StateError('Pedido não recuperado');
      }
      await cloud.enableNetwork();
      final query = cloud
          .collection('historico_rotas')
          .where('motoristaEmail', isEqualTo: 'offline-validation@example.com');
      final before = await query.get(const GetOptions(source: Source.server));
      if (before.docs.isEmpty) {
        await repo.sincronizarPingsOffline().timeout(
          const Duration(seconds: 30),
        );
        final request = FinalizationRequest(
          history: RouteHistoryModel.fromMap(
            Map<String, dynamic>.from(saved.snapshot['finalization'] as Map),
          ),
          motoristaEmail: 'offline-validation@example.com',
          inicio: DateTime.parse(saved.snapshot['start'] as String),
          points: saved.points,
        );
        await repo
            .finalizarOperacao(request)
            .timeout(const Duration(seconds: 30));
        if ((await query.get(
              const GetOptions(source: Source.server),
            )).docs.length !=
            1) {
          throw StateError('Não confirmou recibo');
        }
        // Mantém o pedido local pendente para simular perda de confirmação e reinício.
        debugPrint(
          'FINALIZATION_DEVICE_REMOTE_CONFIRMED:global=1,local=pending',
        );
        showResult(
          'Servidor local confirmou\nPedido local ainda pendente\nAguardando novo encerramento do processo',
        );
      } else {
        await cubit.finalizarRota();
        final global = await query.get(const GetOptions(source: Source.server));
        final personal = await cloud
            .collection('usuarios')
            .doc(auth.currentUser!.uid)
            .collection('historico_rotas')
            .get(const GetOptions(source: Source.server));
        final active = await cloud
            .collection('veiculos_ativos')
            .doc('Veículo de teste')
            .get(const GetOptions(source: Source.server));
        if (global.docs.length != 1 ||
            personal.docs.length != 1 ||
            active.exists ||
            cubit.state.status != TrackingStatus.completed ||
            await outbox.pendingCount != 0) {
          throw StateError('Repetição ou encerramento inconsistente');
        }
        debugPrint(
          'FINALIZATION_DEVICE_CONFIRMED:global=1,personal=1,active=0,pending=0',
        );
        await cubit.close();
        await gps.controller.close();
        await store.close();
        await outbox.close();
        await File(path).delete();
        await File(outboxPath).delete();
        showResult(
          'Finalização aprovada\nPedido recuperado após reinícios\n1 histórico pessoal e 1 operacional\nVeículo retirado, 0 pendências\nSem duplicação após perda de confirmação\nSomente Firebase local',
        );
      }
    }
  } catch (error, stack) {
    debugPrint('FINALIZATION_DEVICE_FAILED:$error\n$stack');
    showResult('Falha no teste local: $error');
  }
}
