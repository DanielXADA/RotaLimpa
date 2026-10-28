// Firestore doubles isolate transaction ordering and writes from the network.
// ignore_for_file: subtype_of_sealed_class
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:coleta_gps/features/citizen/data/collection_execution_publisher.dart';

class _Ref extends Fake implements DocumentReference<Map<String, dynamic>> {
  _Ref(this.path);
  @override
  final String path;
}

class _Collection extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  _Collection(this.path);
  @override
  final String path;
  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) {
    if (path != null && (path.isEmpty || path.contains('/'))) {
      throw ArgumentError('Invalid document id');
    }
    return _Ref('${this.path}/${path ?? 'audit'}');
  }
}

class _Snapshot extends Fake implements DocumentSnapshot<Map<String, dynamic>> {
  _Snapshot(this.reference, this.value);
  @override
  final DocumentReference<Map<String, dynamic>> reference;
  final Map<String, dynamic>? value;
  @override
  bool get exists => value != null;
  @override
  Map<String, dynamic>? data() => value;
}

class _Tx extends Fake implements Transaction {
  _Tx(this.values);
  final Map<String, Map<String, dynamic>> values;
  final reads = <String>[];
  final writes = <String, Map<String, dynamic>>{};
  @override
  Future<DocumentSnapshot<T>> get<T extends Object?>(
    DocumentReference<T> ref,
  ) async {
    expect(
      writes,
      isEmpty,
      reason: 'All transaction reads must precede writes',
    );
    reads.add(ref.path);
    return _Snapshot(_Ref(ref.path), values[ref.path]) as DocumentSnapshot<T>;
  }

  @override
  Transaction update(DocumentReference ref, Map<String, dynamic> data) {
    writes[ref.path] = data;
    return this;
  }

  @override
  Transaction set<T>(DocumentReference<T> ref, T data, [SetOptions? options]) {
    writes[ref.path] = Map<String, dynamic>.from(data as Map);
    return this;
  }
}

class _Db extends Fake implements FirebaseFirestore {
  _Db(Map<String, Map<String, dynamic>> values) : tx = _Tx(values);
  final _Tx tx;
  @override
  DocumentReference<Map<String, dynamic>> doc(String path) => _Ref(path);
  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      _Collection(path);
  @override
  Future<T> runTransaction<T>(
    TransactionHandler<T> handler, {
    Duration timeout = const Duration(seconds: 30),
    int maxAttempts = 5,
  }) => handler(tx);
}

void main() {
  const id = 'route', session = 'route_1791540000000';
  Map<String, dynamic> event({
    String sid = session,
    String status = 'coletando',
  }) => {
    'sessaoId': sid,
    'revisao': 'r',
    'status': status,
    'iniciadoEm': Timestamp(100, 0),
  };
  CollectionExecutionPublisher publisher(_Db db) =>
      CollectionExecutionPublisher(firestore: db);
  test('nova execução usa hora do servidor e não inclui posição', () async {
    final db = _Db({});
    await publisher(db).start(publicId: id, sessionId: session, revision: 'r');
    final d = db.tx.writes['execucoes_coleta/route']!;
    expect(d.keys.toSet(), {
      'municipioId',
      'sessaoId',
      'revisao',
      'iniciadoEm',
      'atualizadoEm',
      'status',
    });
    expect(d['status'], 'coletando');
  });
  test('repetir início na mesma sessão preserva o horário original', () async {
    final db = _Db({'execucoes_coleta/route': event(status: 'pausado')});
    await publisher(db).start(publicId: id, sessionId: session, revision: 'r');
    expect(
      db.tx.writes['execucoes_coleta/route']!.containsKey('iniciadoEm'),
      false,
    );
  });
  test('pausa e retomada atrasadas não alteram outra sessão', () async {
    for (final resume in [false, true]) {
      final db = _Db({
        'execucoes_coleta/route': event(sid: 'route_1791540000010'),
      });
      final p = publisher(db);
      await expectLater(
        resume
            ? p.resume(publicId: id, sessionId: session)
            : p.pause(publicId: id, sessionId: session),
        throwsStateError,
      );
      expect(db.tx.writes, isEmpty);
    }
  });
  test('encerrar escreve estado terminal sem substituir o início', () async {
    final db = _Db({'execucoes_coleta/route': event(status: 'pausado')});
    await publisher(db).finish(publicId: id, sessionId: session);
    expect(db.tx.writes['execucoes_coleta/route']!['status'], 'concluido');
    expect(
      db.tx.writes['execucoes_coleta/route']!.containsKey('iniciadoEm'),
      false,
    );
  });
  test('fechar novamente não converte conclusão em pausa', () async {
    final db = _Db({'execucoes_coleta/route': event(status: 'concluido')});
    await publisher(db).pause(publicId: id, sessionId: session);
    expect(db.tx.writes, isEmpty);
    await expectLater(
      publisher(db).resume(publicId: id, sessionId: session),
      throwsStateError,
    );
    await expectLater(
      publisher(db).start(publicId: id, sessionId: session, revision: 'r'),
      throwsStateError,
    );
  });
  test('fim sem início e revisão alterada não inventam uma execução', () async {
    final db = _Db({});
    await expectLater(
      publisher(db).finish(publicId: id, sessionId: session),
      throwsStateError,
    );
    expect(db.tx.writes, isEmpty);
    final changed = _Db({'execucoes_coleta/route': event()});
    await expectLater(
      publisher(
        changed,
      ).start(publicId: id, sessionId: session, revision: 'other'),
      throwsStateError,
    );
  });
}
