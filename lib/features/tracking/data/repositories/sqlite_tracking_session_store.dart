import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import '../../domain/models/telemetry_point.dart';
import 'tracking_session_store.dart';

/// Snapshot e pontos são confirmados juntos. Dados isolados por UID e rota.
class SqliteTrackingSessionStore implements RestartableTrackingSessionStore {
  final String ownerUid;
  final DatabaseFactory factory;
  final String? databasePath;
  Future<Database>? _opening;
  SqliteTrackingSessionStore({
    required this.ownerUid,
    DatabaseFactory? factory,
    this.databasePath,
  }) : factory = factory ?? databaseFactory {
    if (ownerUid.isEmpty) throw ArgumentError('Conta obrigatória.');
  }
  Future<Database> get _database => _opening ??= _open();
  Future<Database> _open() async => factory.openDatabase(
    databasePath ?? '${await factory.getDatabasesPath()}/rotalimpa_sessions.db',
    options: OpenDatabaseOptions(
      version: 1,
      onCreate: (db, version) async {
        await db.execute(
          'CREATE TABLE sessions (owner_uid TEXT NOT NULL, route_id TEXT NOT NULL, payload TEXT NOT NULL, PRIMARY KEY(owner_uid, route_id))',
        );
        await db.execute(
          'CREATE TABLE session_points (owner_uid TEXT NOT NULL, route_id TEXT NOT NULL, ordinal INTEGER NOT NULL, payload TEXT NOT NULL, PRIMARY KEY(owner_uid, route_id, ordinal))',
        );
      },
    ),
  );
  @override
  Future<void> save(String routeId, TrackingSession session) async {
    final db = await _database;
    await db.transaction((txn) async {
      await txn.insert('sessions', {
        'owner_uid': ownerUid,
        'route_id': routeId,
        'payload': jsonEncode(session.snapshot),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      // Apenas pontos novos: não regrava todo o histórico a cada evento GPS.
      final count =
          Sqflite.firstIntValue(
            await txn.rawQuery(
              'SELECT COUNT(*) FROM session_points WHERE owner_uid = ? AND route_id = ?',
              [ownerUid, routeId],
            ),
          ) ??
          0;
      if (count > session.points.length) {
        throw StateError('A sessão não pode perder pontos registrados.');
      }
      for (var i = count; i < session.points.length; i++) {
        await txn.insert('session_points', {
          'owner_uid': ownerUid,
          'route_id': routeId,
          'ordinal': i,
          'payload': jsonEncode(session.points[i].toMap()),
        });
      }
    });
  }

  @override
  Future<TrackingSession?> load(String routeId) async {
    final db = await _database;
    return db.transaction((txn) async {
      final rows = await txn.query(
        'sessions',
        where: 'owner_uid = ? AND route_id = ?',
        whereArgs: [ownerUid, routeId],
      );
      if (rows.isEmpty) return null;
      final points = await txn.query(
        'session_points',
        where: 'owner_uid = ? AND route_id = ?',
        whereArgs: [ownerUid, routeId],
        orderBy: 'ordinal',
      );
      return TrackingSession(
        snapshot: Map<String, dynamic>.from(
          jsonDecode(rows.single['payload'] as String) as Map,
        ),
        points: points
            .map(
              (p) => TelemetryPoint.fromMap(
                Map<String, dynamic>.from(
                  jsonDecode(p['payload'] as String) as Map,
                ),
              ),
            )
            .toList(),
      );
    });
  }

  @override
  Future<void> prepareNext(String routeId) async {
    final db = await _database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'sessions',
        where: 'owner_uid = ? AND route_id = ?',
        whereArgs: [ownerUid, routeId],
      );
      if (rows.length != 1) {
        throw StateError('Coleta encerrada não encontrada.');
      }
      final payload = jsonDecode(rows.single['payload'] as String) as Map;
      final receipt = payload['finalization'] as Map?;
      if (payload['completed'] != true || receipt?['id'] == null) {
        throw StateError('Aguarde a confirmação do encerramento.');
      }
      await txn.execute(
        'CREATE TABLE IF NOT EXISTS completed_sessions (owner_uid TEXT NOT NULL, operation_id TEXT NOT NULL, route_id TEXT NOT NULL, payload TEXT NOT NULL, points TEXT NOT NULL, PRIMARY KEY(owner_uid, operation_id))',
      );
      final points = await txn.query(
        'session_points',
        where: 'owner_uid = ? AND route_id = ?',
        whereArgs: [ownerUid, routeId],
        orderBy: 'ordinal',
      );
      await txn.insert('completed_sessions', {
        'owner_uid': ownerUid,
        'operation_id': receipt!['id'],
        'route_id': routeId,
        'payload': rows.single['payload'],
        'points': jsonEncode(
          points.map((p) => jsonDecode(p['payload'] as String)).toList(),
        ),
      });
      await txn.delete(
        'session_points',
        where: 'owner_uid = ? AND route_id = ?',
        whereArgs: [ownerUid, routeId],
      );
      await txn.delete(
        'sessions',
        where: 'owner_uid = ? AND route_id = ?',
        whereArgs: [ownerUid, routeId],
      );
    });
  }

  /// Somente metadados: não lê pontos GPS nem altera sessões.
  Future<List<Map<String, dynamic>>> readProgressSnapshots(
    Set<String> routeIds,
    DateTime day,
  ) async {
    if (routeIds.isEmpty) return [];
    final db = await _database;
    return db.transaction((txn) async {
      final placeholders = List.filled(routeIds.length, '?').join(',');
      final result = <Map<String, dynamic>>[];
      Future<void> read(String table, bool active) async {
        final args = <Object?>[ownerUid, ...routeIds];
        var where = 'owner_uid = ? AND route_id IN ($placeholders)';
        if (!active) {
          // Janela de três datas; a decisão pelo dia civil acontece no modelo.
          // Inclui snapshots UTC próximos à meia-noite sem consultar todo o arquivo.
          final days = [-1, 0, 1].map((offset) {
            final d = DateTime(day.year, day.month, day.day + offset);
            return d.toIso8601String().substring(0, 10);
          }).toList();
          where += ' AND (payload LIKE ? OR payload LIKE ? OR payload LIKE ?)';
          args.addAll(days.map((d) => '%"start":"$d%'));
        }
        final rows = await txn.query(
          table,
          columns: ['route_id', 'payload'],
          where: where,
          whereArgs: args,
        );
        for (final row in rows) {
          result.add({
            'routeId': row['route_id'],
            'active': active,
            'snapshot': Map<String, dynamic>.from(
              jsonDecode(row['payload'] as String) as Map,
            ),
          });
        }
      }

      await read('sessions', true);
      final tables = await txn.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'completed_sessions'",
      );
      if (tables.isNotEmpty) await read('completed_sessions', false);
      return result;
    });
  }

  Future<void> close() async {
    await (await _database).close();
    _opening = null;
  }
}
