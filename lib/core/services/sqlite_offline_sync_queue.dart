import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import 'offline_sync_queue.dart';

/// Outbox durável. O UID separa as filas locais; o repositório o acrescenta ao envio.
class SqliteOfflineSyncQueue implements IOfflineSyncQueue {
  final String ownerUid;
  final DatabaseFactory factory;
  final String? databasePath;
  Future<Database>? _opening;

  SqliteOfflineSyncQueue({
    required this.ownerUid,
    DatabaseFactory? factory,
    this.databasePath,
  }) : factory = factory ?? databaseFactory {
    if (ownerUid.isEmpty) {
      throw ArgumentError('A fila exige uma conta autenticada.');
    }
  }

  Future<Database> get _database => _opening ??= _open();
  Future<Database> _open() async {
    final path =
        databasePath ??
        '${await factory.getDatabasesPath()}/rotalimpa_outbox.db';
    return factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, version) => db.execute('''CREATE TABLE pings (
        sequence INTEGER PRIMARY KEY AUTOINCREMENT,
        owner_uid TEXT NOT NULL, id TEXT NOT NULL, payload TEXT NOT NULL,
        UNIQUE(owner_uid, id))'''),
      ),
    );
  }

  @override
  Future<void> enqueue(OfflinePing ping) async {
    final db = await _database;
    await db.insert('pings', {
      'owner_uid': ownerUid,
      'id': ping.id,
      'payload': jsonEncode(ping.toMap()),
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  @override
  Future<List<OfflinePing>> getPendingPings({int? limit}) async {
    final rows = await (await _database).query(
      'pings',
      columns: ['payload'],
      where: 'owner_uid = ?',
      whereArgs: [ownerUid],
      orderBy: 'sequence ASC',
      limit: limit,
    );
    return rows
        .map(
          (row) => OfflinePing.fromMap(
            Map<String, dynamic>.from(
              jsonDecode(row['payload'] as String) as Map,
            ),
          ),
        )
        .toList();
  }

  @override
  Future<void> removePings(List<String> pingIds) async {
    if (pingIds.isEmpty) return;
    await (await _database).transaction((txn) async {
      for (final id in pingIds.toSet()) {
        await txn.delete(
          'pings',
          where: 'owner_uid = ? AND id = ?',
          whereArgs: [ownerUid, id],
        );
      }
    });
  }

  @override
  Future<int> get pendingCount async =>
      Sqflite.firstIntValue(
        await (await _database).rawQuery(
          'SELECT COUNT(*) FROM pings WHERE owner_uid = ?',
          [ownerUid],
        ),
      ) ??
      0;

  @override
  Future<void> clearQueue() async => (await _database).delete(
    'pings',
    where: 'owner_uid = ?',
    whereArgs: [ownerUid],
  );

  /// Usado quando o proprietário do banco controla todo seu ciclo de vida.
  Future<void> close() async {
    await (await _database).close();
    _opening = null;
  }
}
