// ignore_for_file: subtype_of_sealed_class
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:coleta_gps/services/admin_trash_service.dart';
import 'package:coleta_gps/services/admin_management_service.dart';
import 'package:coleta_gps/services/driver_credential_account.dart';

class Token extends Fake implements IdTokenResult {
  @override
  Map<String, dynamic>? get claims => {'admin': true};
  @override
  DateTime? get authTime => DateTime.now();
}

class Admin extends Fake implements User {
  @override
  String get uid => 'admin';
  @override
  Future<IdTokenResult> getIdTokenResult([bool forceRefresh = false]) async =>
      Token();
}

class Auth extends Fake implements FirebaseAuth {
  @override
  User? get currentUser => Admin();
}

class Account extends DriverCredentialAccount {
  int erased = 0;
  bool fail = false;
  @override
  Future<void> erase(String uid, String email, String password) async {
    erased++;
    expect(uid, 'driver');
    expect(email, 'rl-aabbccddeeff@motoristas.rotalimpa.internal');
    expect(password, 'ABCD2345');
    if (fail) throw StateError('Auth indisponível');
  }
}

class MemoryDb extends Fake implements FirebaseFirestore {
  final docs = <String, Map<String, dynamic>>{};
  int sequence = 0;
  bool failFinal = false;
  void Function()? beforeTransaction;
  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      Col(this, path);
  @override
  Future<T> runTransaction<T>(
    TransactionHandler<T> handler, {
    Duration timeout = const Duration(seconds: 30),
    int maxAttempts = 5,
  }) async {
    final hook = beforeTransaction;
    beforeTransaction = null;
    hook?.call();
    final tx = Tx(this);
    final result = await handler(tx);
    if (failFinal && tx.deletes.any((p) => p == 'usuarios/driver')) {
      failFinal = false;
      throw StateError('Conexão interrompida antes do commit');
    }
    for (final write in tx.writes) {
      write();
    }
    return result;
  }
}

class Ref extends Fake implements DocumentReference<Map<String, dynamic>> {
  Ref(this.db, this.path);
  final MemoryDb db;
  @override
  final String path;
  @override
  String get id => path.split('/').last;
  @override
  CollectionReference<Map<String, dynamic>> collection(String child) =>
      Col(db, '$path/$child');
  @override
  Future<DocumentSnapshot<Map<String, dynamic>>> get([
    GetOptions? options,
  ]) async => Snap(this, db.docs[path]);
  @override
  Future<void> set(Map<String, dynamic> data, [SetOptions? options]) async {
    db.docs[path] = resolve(data);
  }
}

class Snap extends Fake implements DocumentSnapshot<Map<String, dynamic>> {
  Snap(this.reference, this.value);
  @override
  final Ref reference;
  final Map<String, dynamic>? value;
  @override
  bool get exists => value != null;
  @override
  Map<String, dynamic>? data() => value == null ? null : Map.from(value!);
}

class QueryDoc extends Fake
    implements QueryDocumentSnapshot<Map<String, dynamic>> {
  QueryDoc(this.reference, this.value);
  @override
  final Ref reference;
  final Map<String, dynamic> value;
  @override
  String get id => reference.id;
  @override
  Map<String, dynamic> data() => Map.from(value);
}

class QuerySnap extends Fake implements QuerySnapshot<Map<String, dynamic>> {
  QuerySnap(this.docs);
  @override
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs;
}

class Col extends Fake implements CollectionReference<Map<String, dynamic>> {
  Col(this.db, this.path, {this.field, this.filter, this.array = false});
  final MemoryDb db;
  @override
  final String path;
  final String? field;
  final Object? filter;
  final bool array;
  @override
  DocumentReference<Map<String, dynamic>> doc([String? id]) =>
      Ref(db, '$path/${id ?? 'auto${++db.sequence}'}');
  @override
  Query<Map<String, dynamic>> where(
    Object field, {
    Object? isEqualTo,
    Object? isNotEqualTo,
    Object? isLessThan,
    Object? isLessThanOrEqualTo,
    Object? isGreaterThan,
    Object? isGreaterThanOrEqualTo,
    Object? arrayContains,
    Iterable<Object?>? arrayContainsAny,
    Iterable<Object?>? whereIn,
    Iterable<Object?>? whereNotIn,
    bool? isNull,
  }) => Col(
    db,
    path,
    field: field.toString(),
    filter: arrayContains ?? isEqualTo,
    array: arrayContains != null,
  );
  @override
  Future<QuerySnapshot<Map<String, dynamic>>> get([
    GetOptions? options,
  ]) async => QuerySnap([
    for (final e in db.docs.entries)
      if (e.key.startsWith('$path/') &&
          e.key.split('/').length == path.split('/').length + 1 &&
          (field == null ||
              (array
                  ? (e.value[field] as List? ?? []).contains(filter)
                  : e.value[field] == filter)))
        QueryDoc(Ref(db, e.key), e.value),
  ]);
  @override
  Stream<QuerySnapshot<Map<String, dynamic>>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) => get().asStream();
}

Map<String, dynamic> resolve(Map<String, dynamic> data) => {
  for (final e in data.entries)
    e.key: e.value == FieldValue.serverTimestamp() ? Timestamp.now() : e.value,
};

class Tx extends Fake implements Transaction {
  Tx(this.db);
  final MemoryDb db;
  final writes = <void Function()>[], deletes = <String>[];
  @override
  Future<DocumentSnapshot<T>> get<T extends Object?>(
    DocumentReference<T> ref,
  ) async {
    expect(writes, isEmpty, reason: 'Todas as leituras precedem as gravações');
    return Snap(Ref(db, ref.path), db.docs[ref.path]) as DocumentSnapshot<T>;
  }

  @override
  Transaction set<T>(DocumentReference<T> ref, T data, [SetOptions? options]) {
    writes.add(
      () => db.docs[ref.path] = resolve(Map<String, dynamic>.from(data as Map)),
    );
    return this;
  }

  @override
  Transaction update(DocumentReference ref, Map<String, dynamic> data) {
    writes.add(
      () => db.docs[ref.path] = {...?db.docs[ref.path], ...resolve(data)},
    );
    return this;
  }

  @override
  Transaction delete(DocumentReference ref) {
    deletes.add(ref.path);
    writes.add(() => db.docs.remove(ref.path));
    return this;
  }
}

void seed(MemoryDb db) {
  db.docs['usuarios/driver'] = {
    'tipo': 'motorista',
    'nome': 'Motorista',
    'email': 'rl-aabbccddeeff@motoristas.rotalimpa.internal',
    'loginId': 'RL-AABBCCDDEEFF',
    'ativo': false,
    'arquivado': true,
    'escalaAtualId': '',
  };
  db.docs['credenciais_motoristas/driver'] = {
    'motoristaUid': 'driver',
    'loginId': 'RL-AABBCCDDEEFF',
    'emailAuth': 'rl-aabbccddeeff@motoristas.rotalimpa.internal',
    'senha': 'ABCD2345',
    'versao': 1,
  };
  db.docs['acessos_motoristas/RL-AABBCCDDEEFF'] = {
    'emailAuth': 'rl-aabbccddeeff@motoristas.rotalimpa.internal',
    'ativo': true,
  };
  db.docs['usuarios/driver/historico_rotas/h1'] = {'id': 'h1'};
  db.docs['usuarios/driver/preferencias/coleta'] = {'bairroColeta': 'Bairro'};
  db.docs['historico_rotas/global1'] = {'motoristaUid': 'driver'};
}

void main() {
  late MemoryDb db;
  late Account account;
  late AdminTrashService service;
  setUp(() {
    db = MemoryDb();
    account = Account();
    service = AdminTrashService(firestore: db, auth: Auth(), account: account);
  });
  test('cadastro ativo não é removido nem recebe diário', () async {
    db.docs['veiculos/t'] = {'ativo': true};
    await expectLater(
      service.permanentlyDelete('veiculos', 't'),
      throwsStateError,
    );
    expect(db.docs.containsKey('veiculos/t'), isTrue);
    expect(db.docs.keys.any((p) => p.startsWith('exclusoes_')), isFalse);
  });
  test('exclusão física é idempotente e mantém recibo mínimo', () async {
    db.docs['veiculos/t'] = {'nome': 'T', 'ativo': false, 'arquivado': true};
    await service.permanentlyDelete('veiculos', 't');
    await service.permanentlyDelete('veiculos', 't');
    expect(db.docs.containsKey('veiculos/t'), isFalse);
    expect(
      db.docs['exclusoes_administrativas/veiculos__t']?['fase'],
      'concluida',
    );
    expect(
      db.docs.keys
          .where((p) => p.startsWith('auditoria_administrativa/'))
          .length,
      1,
    );
  });
  test('dependência em escala bloqueia antes de qualquer remoção', () async {
    db.docs['veiculos/t'] = {'nome': 'T', 'ativo': false, 'arquivado': true};
    db.docs['escalas/s'] = {'status': 'Rascunho', 'veiculoId': 't'};
    await expectLater(
      service.permanentlyDelete('veiculos', 't'),
      throwsStateError,
    );
    expect(
      db.docs.containsKey('exclusoes_administrativas/veiculos__t'),
      isFalse,
    );
  });
  test(
    'motorista tem login, aliases, credencial e filhos removidos; histórico global permanece',
    () async {
      seed(db);
      await service.permanentlyDelete('usuarios', 'driver');
      expect(account.erased, 1);
      expect(db.docs.containsKey('usuarios/driver'), isFalse);
      expect(
        db.docs.keys.any((p) => p.startsWith('usuarios/driver/')),
        isFalse,
      );
      expect(
        db.docs.keys.any((p) => p.startsWith('acessos_motoristas/')),
        isFalse,
      );
      expect(db.docs.containsKey('credenciais_motoristas/driver'), isFalse);
      expect(db.docs.containsKey('historico_rotas/global1'), isTrue);
    },
  );
  test(
    'falha no login conserva cadastro na Lixeira e bloqueia restauração',
    () async {
      seed(db);
      account.fail = true;
      await expectLater(
        service.permanentlyDelete('usuarios', 'driver'),
        throwsStateError,
      );
      expect(db.docs['usuarios/driver']?['arquivado'], isTrue);
      expect(
        db.docs['exclusoes_administrativas/usuarios__driver']?['fase'],
        'preparada',
      );
      await expectLater(
        AdminManagementService(
          firestore: db,
          actorUid: 'admin',
        ).archive('usuarios', 'driver', restore: true),
        throwsStateError,
      );
    },
  );
  test(
    'retomada após falha final não tenta excluir o login novamente',
    () async {
      seed(db);
      db.failFinal = true;
      await expectLater(
        service.permanentlyDelete('usuarios', 'driver'),
        throwsStateError,
      );
      expect(account.erased, 1);
      expect(
        db.docs['exclusoes_administrativas/usuarios__driver']?['fase'],
        'auth_excluido',
      );
      await service.permanentlyDelete('usuarios', 'driver');
      expect(account.erased, 1);
      expect(db.docs.containsKey('usuarios/driver'), isFalse);
    },
  );
  test(
    'conta antiga sem senha exige assistência e ainda pode ser restaurada',
    () async {
      seed(db);
      db.docs.remove('credenciais_motoristas/driver');
      await expectLater(
        service.permanentlyDelete('usuarios', 'driver'),
        throwsStateError,
      );
      expect(account.erased, 0);
      expect(
        db.docs.containsKey('exclusoes_administrativas/usuarios__driver'),
        isFalse,
      );
    },
  );
  test(
    'mudança de credencial antes da preparação interrompe a operação',
    () async {
      seed(db);
      db.beforeTransaction = () {
        db.docs['credenciais_motoristas/driver']!['versao'] = 2;
      };
      await expectLater(
        service.permanentlyDelete('usuarios', 'driver'),
        throwsStateError,
      );
      expect(account.erased, 0);
    },
  );
}
