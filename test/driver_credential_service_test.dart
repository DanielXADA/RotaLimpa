// ignore_for_file: subtype_of_sealed_class
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:coleta_gps/services/driver_credential_service.dart';
import 'package:coleta_gps/services/driver_credential_account.dart';
import 'package:coleta_gps/services/driver_login_resolver.dart';
import 'package:coleta_gps/models/saved_driver_access.dart';

const oldId = 'RL-AABBCCDDEEFF', nextId = 'RL-112233445566';
const email = 'rl-aabbccddeeff@motoristas.rotalimpa.internal';
const oldPassword = 'ABCD2345', nextPassword = 'WXYZ6789';

class _Token extends Fake implements IdTokenResult {
  @override
  Map<String, dynamic>? get claims => {'admin': true};
  @override
  DateTime? get authTime => DateTime.now();
}

class _User extends Fake implements User {
  @override
  String get uid => 'admin';
  @override
  Future<IdTokenResult> getIdTokenResult([bool forceRefresh = false]) async =>
      _Token();
}

class _Auth extends Fake implements FirebaseAuth {
  @override
  User? get currentUser => _User();
}

class MemoryCredentialsDb extends Fake implements FirebaseFirestore {
  final docs = <String, Map<String, dynamic>>{};
  int sequence = 0;
  bool failFinalCommit = false;
  bool loseCommitResponse = false;
  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      _Col(this, path);
  @override
  Future<T> runTransaction<T>(
    TransactionHandler<T> handler, {
    Duration timeout = const Duration(seconds: 30),
    int maxAttempts = 5,
  }) async {
    final tx = _Tx(this);
    final value = await handler(tx);
    if (failFinalCommit && tx.finalizes) {
      failFinalCommit = false;
      throw StateError('Resposta do commit perdida');
    }
    for (final write in tx.writes) {
      write();
    }
    if (loseCommitResponse) {
      loseCommitResponse = false;
      throw StateError('Resposta do commit perdida');
    }
    return value;
  }
}

class _Ref extends Fake implements DocumentReference<Map<String, dynamic>> {
  _Ref(this.db, this.path);
  final MemoryCredentialsDb db;
  @override
  final String path;
  @override
  String get id => path.split('/').last;
  @override
  Future<DocumentSnapshot<Map<String, dynamic>>> get([
    GetOptions? options,
  ]) async => _Snap(this, db.docs[path]);
  @override
  CollectionReference<Map<String, dynamic>> collection(String child) =>
      _Col(db, '$path/$child');
}

class _Snap extends Fake implements DocumentSnapshot<Map<String, dynamic>> {
  _Snap(this.reference, this.value);
  @override
  final DocumentReference<Map<String, dynamic>> reference;
  final Map<String, dynamic>? value;
  @override
  bool get exists => value != null;
  @override
  Map<String, dynamic>? data() => value == null ? null : Map.from(value!);
}

class _QueryDoc extends Fake
    implements QueryDocumentSnapshot<Map<String, dynamic>> {
  _QueryDoc(this.reference, this.value);
  @override
  final DocumentReference<Map<String, dynamic>> reference;
  final Map<String, dynamic> value;
  @override
  Map<String, dynamic> data() => value;
}

class _QuerySnap extends Fake implements QuerySnapshot<Map<String, dynamic>> {
  _QuerySnap(this.docs);
  @override
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs;
}

class _Col extends Fake implements CollectionReference<Map<String, dynamic>> {
  _Col(this.db, this.path, {this.filter});
  final MemoryCredentialsDb db;
  @override
  final String path;
  final Object? filter;
  @override
  DocumentReference<Map<String, dynamic>> doc([String? id]) =>
      _Ref(db, '$path/${id ?? 'auto${++db.sequence}'}');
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
  }) => _Col(db, path, filter: isEqualTo);
  @override
  Future<QuerySnapshot<Map<String, dynamic>>> get([
    GetOptions? options,
  ]) async => _QuerySnap([
    for (final entry in db.docs.entries)
      if (entry.key.startsWith('$path/') &&
          entry.key.split('/').length == path.split('/').length + 1 &&
          (filter == null || entry.value['motoristaUid'] == filter))
        _QueryDoc(_Ref(db, entry.key), entry.value),
  ]);
}

class _Tx extends Fake implements Transaction {
  _Tx(this.db);
  final MemoryCredentialsDb db;
  final writes = <void Function()>[];
  bool finalizes = false;
  @override
  Future<DocumentSnapshot<T>> get<T extends Object?>(
    DocumentReference<T> ref,
  ) async {
    expect(writes, isEmpty, reason: 'Não ler depois de escrever');
    return _Snap(_Ref(db, ref.path), db.docs[ref.path]) as DocumentSnapshot<T>;
  }

  Map<String, dynamic> resolve(Map<String, dynamic> values) => {
    for (final e in values.entries)
      if (e.value != FieldValue.delete())
        e.key: e.value == FieldValue.serverTimestamp()
            ? Timestamp.now()
            : e.value,
  };
  @override
  Transaction set<T>(DocumentReference<T> ref, T data, [SetOptions? options]) {
    final v = Map<String, dynamic>.from(data as Map);
    if (v['versao'] == 2) finalizes = true;
    writes.add(() => db.docs[ref.path] = resolve(v));
    return this;
  }

  @override
  Transaction update(DocumentReference ref, Map<String, dynamic> data) {
    writes.add(() {
      final v = Map<String, dynamic>.from(db.docs[ref.path] ?? {});
      for (final e in data.entries) {
        if (e.value == FieldValue.delete()) {
          v.remove(e.key);
        } else {
          v[e.key] = e.value == FieldValue.serverTimestamp()
              ? Timestamp.now()
              : e.value;
        }
      }
      db.docs[ref.path] = v;
    });
    return this;
  }
}

class TestCredentialAccount extends DriverCredentialAccount {
  String password = oldPassword;
  bool loseResponse = false;
  int attempts = 0;
  @override
  Future<void> verify(String uid, String email, String password) async {
    if (uid != 'driver' || email != thisEmail || password != this.password) {
      throw StateError('Senha inválida');
    }
  }

  String get thisEmail => email;
  @override
  Future<void> renew(String uid, String email, String old, String next) async {
    attempts++;
    if (password != old && password != next) throw StateError('Senha inválida');
    password = next;
    if (loseResponse) {
      loseResponse = false;
      throw StateError('Resposta do Auth perdida');
    }
  }
}

DriverCredentialService fixture(
  MemoryCredentialsDb db,
  TestCredentialAccount account, {
  bool vault = true,
}) {
  db.docs['usuarios/driver'] = {
    'tipo': 'motorista',
    'email': email,
    'loginId': oldId,
    'ativo': true,
    'escalaAtualId': '',
  };
  if (vault) {
    db.docs['credenciais_motoristas/driver'] = {
      'motoristaUid': 'driver',
      'loginId': oldId,
      'senha': oldPassword,
      'emailAuth': email,
      'versao': 1,
    };
  }
  db.docs['acessos_motoristas/$oldId'] = {'emailAuth': email, 'ativo': true};
  return DriverCredentialService(
    firestore: db,
    auth: _Auth(),
    account: account,
  );
}

void main() {
  test(
    'novo cadastro guarda perfil, cofre e alias sem senha no perfil',
    () async {
      final db = MemoryCredentialsDb();
      final s = fixture(db, TestCredentialAccount(), vault: false);
      final profile = Map<String, dynamic>.from(db.docs['usuarios/driver']!);
      db.docs.clear();
      await s.createProfile('driver', profile, oldId, oldPassword);
      expect(db.docs['usuarios/driver']?.containsKey('senha'), isFalse);
      expect(db.docs['credenciais_motoristas/driver']?['senha'], oldPassword);
      expect(db.docs['acessos_motoristas/$oldId']?['ativo'], isTrue);
    },
  );
  test(
    'resposta perdida do cadastro é conferida no servidor antes de considerar falha',
    () async {
      final db = MemoryCredentialsDb()..loseCommitResponse = true;
      final s = fixture(db, TestCredentialAccount(), vault: false);
      final profile = Map<String, dynamic>.from(db.docs['usuarios/driver']!);
      db.docs.clear();
      await s.createProfile('driver', profile, oldId, oldPassword);
      expect(db.docs['credenciais_motoristas/driver']?['versao'], 1);
      expect(db.docs['usuarios/driver']?['email'], email);
    },
  );
  test(
    'consulta exige vínculo privado e não expõe senha na auditoria',
    () async {
      final db = MemoryCredentialsDb();
      final s = fixture(db, TestCredentialAccount());
      final result = await s.reveal('driver');
      expect(result?.id, oldId);
      final audit = db.docs.entries
          .firstWhere((e) => e.key.startsWith('auditoria_'))
          .value;
      expect(audit['acao'], 'consultar_credenciais');
      expect(audit.toString(), isNot(contains(oldPassword)));
    },
  );
  test('vincular confere senha e mantém UID e ID existentes', () async {
    final db = MemoryCredentialsDb();
    final s = fixture(db, TestCredentialAccount(), vault: false);
    await expectLater(s.attach('driver', 'ERRD2345'), throwsStateError);
    expect(db.docs.containsKey('credenciais_motoristas/driver'), isFalse);
    final result = await s.attach('driver', oldPassword);
    expect(result.id, oldId);
    expect(result.uid, 'driver');
  });
  test(
    'renovar mantém identidade Auth e histórico, troca alias e invalida sessão',
    () async {
      final db = MemoryCredentialsDb();
      final a = TestCredentialAccount();
      final s = fixture(db, a);
      db.docs['historico_rotas/h'] = {'motoristaUid': 'driver'};
      final result = await s.renew(
        'driver',
        id: nextId,
        password: nextPassword,
      );
      expect(result.email, email);
      expect(result.uid, 'driver');
      expect(result.version, 2);
      expect(a.password, nextPassword);
      expect(db.docs['acessos_motoristas/$oldId']?['ativo'], isFalse);
      expect(db.docs['acessos_motoristas/$nextId']?['emailAuth'], email);
      expect(
        db.docs['usuarios/driver']?['credenciaisRevogadasEm'],
        isA<Timestamp>(),
      );
      expect(db.docs['usuarios/driver']?['credencialEmAtualizacao'], isFalse);
      expect(db.docs['historico_rotas/h']?['motoristaUid'], 'driver');
    },
  );
  test(
    'resposta perdida no Auth deixa pendência recuperável com a mesma senha',
    () async {
      final db = MemoryCredentialsDb();
      final a = TestCredentialAccount()..loseResponse = true;
      final s = fixture(db, a);
      await expectLater(
        s.renew('driver', id: nextId, password: nextPassword),
        throwsStateError,
      );
      expect(db.docs['usuarios/driver']?['credencialEmAtualizacao'], isTrue);
      final pending = await s.reveal('driver');
      expect(pending?.pending?.password, nextPassword);
      await expectLater(
        s.renew('driver', id: oldId, password: 'ZZZZ2345'),
        throwsStateError,
      );
      final result = await s.resume('driver');
      expect(result.id, nextId);
      expect(result.version, 2);
      expect(a.password, nextPassword);
    },
  );
  test(
    'falha no commit final preserva journal e permite retomada idempotente',
    () async {
      final db = MemoryCredentialsDb()..failFinalCommit = true;
      final s = fixture(db, TestCredentialAccount());
      await expectLater(
        s.renew('driver', id: nextId, password: nextPassword),
        throwsStateError,
      );
      expect((await s.reveal('driver'))?.pending, isNotNull);
      final result = await s.resume('driver');
      expect(result.version, 2);
      expect((await s.resume('driver')).version, 2);
    },
  );
  test(
    'ID reservado por outro motorista e senha repetida são recusados',
    () async {
      final db = MemoryCredentialsDb();
      final s = fixture(db, TestCredentialAccount());
      db.docs['acessos_motoristas/$nextId'] = {
        'emailAuth': 'rl-000000000000@motoristas.rotalimpa.internal',
        'ativo': false,
      };
      await expectLater(
        s.renew('driver', id: nextId, password: nextPassword),
        throwsStateError,
      );
      await expectLater(
        s.renew('driver', id: oldId, password: oldPassword),
        throwsStateError,
      );
      expect(db.docs['usuarios/driver']?['credencialEmAtualizacao'], isNull);
    },
  );
  test(
    'atribuição ativa, reserva de execução e motorista arquivado bloqueiam renovação',
    () async {
      for (final state in ['scale', 'execution', 'archived']) {
        final db = MemoryCredentialsDb();
        final s = fixture(db, TestCredentialAccount());
        if (state == 'archived') {
          db.docs['usuarios/driver']!['arquivado'] = true;
        } else {
          db.docs['escalas/s'] = {
            'motoristaUid': 'driver',
            'status': state == 'scale' ? 'Ativa' : 'Cancelada',
          };
          if (state == 'execution') {
            db.docs['escalas/s/controle/execucao'] = {'status': 'pausado'};
          }
        }
        await expectLater(
          s.renew('driver', id: nextId, password: nextPassword),
          throwsStateError,
        );
        expect(db.docs['usuarios/driver']?['credencialEmAtualizacao'], isNull);
      }
    },
  );
  test(
    'alias não existe usa formato anterior; alias novo aponta à mesma conta',
    () {
      expect(DriverLoginResolver.resolveData(oldId, null), email);
      expect(
        DriverLoginResolver.resolveData(nextId, {
          'emailAuth': email,
          'ativo': true,
        }),
        email,
      );
      expect(
        () => DriverLoginResolver.resolveData(oldId, {
          'emailAuth': email,
          'ativo': false,
        }),
        throwsFormatException,
      );
      expect(
        () => DriverLoginResolver.resolveData(nextId, {
          'emailAuth': 'personal@example.com',
          'ativo': true,
        }),
        throwsFormatException,
      );
    },
  );
  test('cofre inválido não mostra QR ou senha', () {
    expect(
      () => SavedDriverAccess.fromMap('driver', {'motoristaUid': 'other'}),
      throwsFormatException,
    );
  });
}
