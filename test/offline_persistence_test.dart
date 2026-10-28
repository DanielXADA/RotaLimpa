import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:coleta_gps/core/services/offline_sync_queue.dart';
import 'package:coleta_gps/core/services/sqlite_offline_sync_queue.dart';
import 'package:coleta_gps/core/services/offline_queue_synchronizer.dart';

OfflinePing ping(String id) => OfflinePing(
  id: id,
  rotaId: 'saobras',
  veiculoId: 'Caminhão 05',
  latitude: -1.45,
  longitude: -48.49,
  speed: 0,
  heading: 0,
  timestamp: DateTime.utc(2026, 10, 3),
);
void main() {
  sqfliteFfiInit();
  late Directory dir;
  late String path;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('rotalimpa-outbox-');
    path = '${dir.path}/outbox.db';
  });
  tearDown(() async {
    await dir.delete(recursive: true);
  });
  SqliteOfflineSyncQueue queue(String uid) => SqliteOfflineSyncQueue(
    ownerUid: uid,
    factory: databaseFactoryFfi,
    databasePath: path,
  );
  test('posições sobrevivem ao fechamento e reabertura do SQLite', () async {
    final first = queue('driver');
    await first.enqueue(ping('1'));
    await first.enqueue(ping('2'));
    await first.close();
    final reopened = queue('driver');
    expect(await reopened.pendingCount, 2);
    expect((await reopened.getPendingPings()).map((p) => p.id), ['1', '2']);
    await reopened.close();
  });
  test('UID isola consulta, exclusão e limpeza entre contas', () async {
    final a = queue('a');
    await a.enqueue(ping('same'));
    await a.close();
    final b = queue('b');
    expect(await b.pendingCount, 0);
    await b.enqueue(ping('same'));
    await b.clearQueue();
    await b.close();
    final restored = queue('a');
    expect(await restored.pendingCount, 1);
    await restored.close();
  });
  test('ID duplicado mantém um registro e seu conteúdo original', () async {
    final q = queue('driver');
    await q.enqueue(ping('same'));
    await q.enqueue(ping('same'));
    expect(await q.pendingCount, 1);
    await q.close();
  });
  test('envio confirmado remove somente IDs do lote', () async {
    final q = queue('driver');
    for (final id in ['1', '2', '3']) {
      await q.enqueue(ping(id));
    }
    await q.removePings(['1', '2']);
    expect((await q.getPendingPings()).single.id, '3');
    await q.close();
  });
  test(
    'fila grande envia lotes limitados, sem apagar antes de confirmação',
    () async {
      final q = queue('driver');
      for (var i = 0; i < 27; i++) {
        await q.enqueue(ping('$i'));
      }
      final sizes = <int>[];
      final sent = <String>{};
      final sync = OfflineQueueSynchronizer(
        queue: q,
        canSynchronize: () => true,
        sendBatch: (batch) async {
          sizes.add(batch.length);
          expect(await q.pendingCount, 27 - sent.length);
          sent.addAll(batch.map((p) => p.id));
        },
      );
      expect(await sync.synchronize(), 27);
      expect(sizes, [10, 10, 7]);
      expect(await q.pendingCount, 0);
      await q.close();
    },
  );
  test(
    'interrupção preserva lote não confirmado e reenvia mesmos IDs após reabrir',
    () async {
      final q = queue('driver');
      for (var i = 0; i < 12; i++) {
        await q.enqueue(ping('$i'));
      }
      var batches = 0;
      final remote = <String>{};
      final sync = OfflineQueueSynchronizer(
        queue: q,
        canSynchronize: () => true,
        sendBatch: (batch) async {
          remote.addAll(batch.map((p) => p.id));
          if (++batches == 2) throw StateError('Confirmação perdida');
        },
      );
      await expectLater(sync.synchronize(), throwsStateError);
      expect(await q.pendingCount, 2);
      await q.close();
      final reopened = queue('driver');
      final retry = OfflineQueueSynchronizer(
        queue: reopened,
        canSynchronize: () => true,
        sendBatch: (batch) async {
          remote.addAll(batch.map((p) => p.id));
        },
      );
      expect(await retry.synchronize(), 2);
      expect(remote.length, 12);
      expect(await reopened.pendingCount, 0);
      await reopened.close();
    },
  );
  test('chamadas simultâneas compartilham uma drenagem', () async {
    final q = queue('driver');
    await q.enqueue(ping('1'));
    final gate = Completer<void>();
    var sends = 0;
    final sync = OfflineQueueSynchronizer(
      queue: q,
      canSynchronize: () => true,
      sendBatch: (batch) async {
        sends++;
        await gate.future;
      },
    );
    final a = sync.synchronize();
    final b = sync.synchronize();
    gate.complete();
    await Future.wait([a, b]);
    expect(sends, 1);
    await q.close();
  });
  test(
    'troca de conta durante envio conserva a pendência da conta original',
    () async {
      final q = queue('driver');
      await q.enqueue(ping('1'));
      var owns = true;
      final sync = OfflineQueueSynchronizer(
        queue: q,
        canSynchronize: () => owns,
        sendBatch: (batch) async {
          owns = false;
        },
      );
      expect(await sync.synchronize(), 0);
      expect(await q.pendingCount, 1);
      await q.close();
    },
  );
  test('negação de acesso não apaga nem confirma posições', () async {
    final q = queue('driver');
    await q.enqueue(ping('1'));
    final sync = OfflineQueueSynchronizer(
      queue: q,
      canSynchronize: () => true,
      sendBatch: (batch) async {
        throw StateError('permission-denied');
      },
    );
    await expectLater(sync.synchronize(), throwsStateError);
    expect(await q.pendingCount, 1);
    await q.close();
  });
}
