// Validação isolada: app Firebase secundário, projeto demo e banco SQLite próprio.
// Não importa main.dart nem acessa a conta ou o projeto Firebase de produção.
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:sqflite/sqflite.dart';
import 'package:coleta_gps/core/services/sqlite_offline_sync_queue.dart';
import 'package:coleta_gps/features/tracking/data/repositories/tracking_repository.dart';
import 'package:coleta_gps/features/tracking/domain/models/vehicle_telemetry.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final app = await Firebase.initializeApp(
      name: 'offline-validation',
      options: const FirebaseOptions(
        apiKey: 'fake-api-key-offline-validation',
        appId: '1:1234567890:android:offlinevalidation',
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
    final store = FirebaseFirestore.instanceFor(app: app);
    store.useFirestoreEmulator('127.0.0.1', 8085);
    await store.disableNetwork();
    final path = '${await getDatabasesPath()}/rotalimpa_offline_validation.db';
    final queue = SqliteOfflineSyncQueue(
      ownerUid: auth.currentUser!.uid,
      databasePath: path,
    );
    final count = await queue.pendingCount;
    final repo = TrackingRepository(
      auth: auth,
      firestore: store,
      offlineQueue: queue,
    );
    if (count == 0) {
      for (var i = 0; i < 2; i++) {
        await repo.atualizarPosicaoAtiva(
          VehicleTelemetry(
            veiculoId: 'Veículo de teste',
            motoristaEmail: 'offline-validation@example.com',
            rotaId: 'offline-validation-route',
            latitude: -1.45 + i * 0.001,
            longitude: -48.49,
            speed: 0,
            heading: 0,
            status: 'em_rota',
            ultimaAtualizacao: DateTime.utc(2026, 10, 3, 19, 0, i * 5),
          ),
        );
      }
      if (await queue.pendingCount != 2) {
        throw StateError('Não salvou os dois pontos');
      }
      debugPrint('OFFLINE_DEVICE_SEEDED:2');
      runApp(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: Text(
                'Teste isolado\n2 posições salvas sem rede\nAguardando reabertura',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      );
    } else {
      if (count != 2) {
        throw StateError('Quantidade recuperada incorreta: $count');
      }
      debugPrint('OFFLINE_DEVICE_RECOVERED:2');
      await store.enableNetwork();
      await repo.sincronizarPingsOffline().timeout(const Duration(seconds: 30));
      final remote = await store
          .collection('telemetria_pings')
          .where('motoristaUid', isEqualTo: auth.currentUser!.uid)
          .get(const GetOptions(source: Source.server));
      if (remote.docs.length != 2 || await queue.pendingCount != 0) {
        throw StateError('Confirmação ou duplicação incorreta');
      }
      debugPrint('OFFLINE_DEVICE_CONFIRMED:remote=2,pending=0');
      await queue.close();
      await File(path).delete();
      runApp(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: Text(
                'Teste isolado aprovado\n2 posições recuperadas após encerrar o app\n2 recebidas no Firebase local\n0 pendências, sem duplicação',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      );
    }
  } catch (error, stack) {
    debugPrint('OFFLINE_DEVICE_FAILED:$error\n$stack');
    runApp(
      MaterialApp(
        home: Scaffold(body: Center(child: Text('Falha na validação: $error'))),
      ),
    );
  }
}
