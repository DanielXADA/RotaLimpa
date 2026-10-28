import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/driver_credentials.dart';
import '../models/saved_driver_access.dart';
import 'driver_credential_account.dart';

class DriverCredentialService {
  DriverCredentialService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    DriverCredentialAccount? account,
  }) : db = firestore ?? FirebaseFirestore.instance,
       auth = auth ?? FirebaseAuth.instance,
       account = account ?? DriverCredentialAccount();
  final FirebaseFirestore db;
  final FirebaseAuth auth;
  final DriverCredentialAccount account;
  DocumentReference<Map<String, dynamic>> _vault(String uid) =>
      db.collection('credenciais_motoristas').doc(uid);
  DocumentReference<Map<String, dynamic>> _profile(String uid) =>
      db.collection('usuarios').doc(uid);
  DocumentReference<Map<String, dynamic>> _alias(String id) =>
      db.collection('acessos_motoristas').doc(id);
  Future<String> _actor() async {
    final user = auth.currentUser;
    final token = await user?.getIdTokenResult();
    if (user == null ||
        token?.claims?['admin'] != true ||
        token?.authTime == null ||
        DateTime.now().difference(token!.authTime!) >
            const Duration(minutes: 5)) {
      throw StateError('Confirme novamente a senha da conta administrativa.');
    }
    return user.uid;
  }

  void _audit(Transaction tx, String uid, String actor, String action) =>
      tx.set(db.collection('auditoria_administrativa').doc(), {
        'autorUid': actor,
        'cadastro': 'usuarios',
        'recursoId': uid,
        'acao': action,
        'campos': ['credenciais'],
        'criadoEm': FieldValue.serverTimestamp(),
      });
  Map<String, dynamic> _driver(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final d = snapshot.data();
    if (d == null || d['tipo'] != 'motorista') {
      throw StateError('Motorista não encontrado.');
    }
    return d;
  }

  Future<SavedDriverAccess?> reveal(String uid) async {
    final actor = await _actor();
    final snapshot = await _vault(
      uid,
    ).get(const GetOptions(source: Source.server));
    if (!snapshot.exists) return null;
    final saved = SavedDriverAccess.fromMap(uid, snapshot.data()!);
    await db.runTransaction((tx) async {
      _audit(tx, uid, actor, 'consultar_credenciais');
    });
    return saved;
  }

  Future<void> createProfile(
    String uid,
    Map<String, dynamic> profile,
    String id,
    String password,
  ) async {
    final actor = await _actor();
    final saved = SavedDriverAccess(
      uid: uid,
      id: id,
      password: password.trim().toUpperCase(),
      email: profile['email'] as String,
      version: 1,
    );
    try {
      await db.runTransaction((tx) async {
        final existing = await tx.get(_alias(id));
        if (existing.exists) {
          throw StateError('Este ID já foi utilizado. Gere outro ID.');
        }
        tx.set(_profile(uid), profile);
        tx.set(_vault(uid), saved.fields(actor));
        tx.set(_alias(id), {'emailAuth': saved.email, 'ativo': true});
        _audit(tx, uid, actor, 'cadastrar');
      });
    } catch (_) {
      // Não apagar uma conta se o commit foi aceito, mas a resposta se perdeu.
      final p = await _profile(
        uid,
      ).get(const GetOptions(source: Source.server));
      final v = await _vault(uid).get(const GetOptions(source: Source.server));
      final alias = await _alias(
        id,
      ).get(const GetOptions(source: Source.server));
      if (p.data()?['email'] == saved.email &&
          p.data()?['loginId'] == id &&
          v.data()?['senha'] == saved.password &&
          v.data()?['motoristaUid'] == uid &&
          alias.data()?['ativo'] == true &&
          alias.data()?['emailAuth'] == saved.email) {
        return;
      }
      rethrow;
    }
  }

  Future<SavedDriverAccess> attach(String uid, String password) async {
    final actor = await _actor();
    final p = _driver(
      await _profile(uid).get(const GetOptions(source: Source.server)),
    );
    final id = p['loginId'], email = p['email'];
    final pin = password.trim().toUpperCase();
    if (id is! String ||
        !DriverCredentials.validId(id) ||
        email is! String ||
        !SavedDriverAccess.internalEmail(email) ||
        !DriverCredentials.validPin(pin)) {
      throw StateError(
        'Este cadastro precisa de recuperação assistida para emitir um crachá atual.',
      );
    }
    await account.verify(uid, email, pin);
    final saved = SavedDriverAccess(
      uid: uid,
      id: id,
      password: pin,
      email: email,
      version: 1,
    );
    await db.runTransaction((tx) async {
      final profile = _driver(await tx.get(_profile(uid)));
      final vault = await tx.get(_vault(uid));
      final alias = await tx.get(_alias(id));
      if (vault.exists) {
        throw StateError('A credencial já foi vinculada. Reabra a consulta.');
      }
      if (profile['email'] != email ||
          profile['loginId'] != id ||
          (alias.exists && alias.data()?['emailAuth'] != email)) {
        throw StateError('O cadastro mudou. Reabra a consulta.');
      }
      tx.set(_vault(uid), saved.fields(actor));
      tx.set(_alias(id), {'emailAuth': email, 'ativo': true});
      _audit(tx, uid, actor, 'vincular_credenciais');
    });
    return saved;
  }

  Future<void> _idle(String uid) async {
    final scales = await db
        .collection('escalas')
        .where('motoristaUid', isEqualTo: uid)
        .get(const GetOptions(source: Source.server));
    if (scales.docs.any((s) => s.data()['status'] == 'Ativa')) {
      throw StateError(
        'Conclua ou remova a atribuição ativa antes de renovar o acesso.',
      );
    }
    for (final scale in scales.docs) {
      final lock = await scale.reference
          .collection('controle')
          .doc('execucao')
          .get(const GetOptions(source: Source.server));
      if (lock.exists && lock.data()?['status'] != 'concluido') {
        throw StateError(
          'Há uma execução pendente. Resolva a execução antes de renovar o acesso.',
        );
      }
    }
  }

  Future<SavedDriverAccess> renew(
    String uid, {
    required String id,
    required String password,
  }) async {
    final actor = await _actor();
    id = id.trim().toUpperCase();
    password = password.trim().toUpperCase();
    if (!DriverCredentials.validId(id) ||
        !DriverCredentials.validPin(password)) {
      throw StateError(
        'Use um ID RL-XXXXXXXXXXXX e uma senha válida de oito caracteres.',
      );
    }
    await _idle(uid);
    final operation = db.collection('auditoria_administrativa').doc().id;
    final prepared = await db.runTransaction<SavedDriverAccess>((tx) async {
      final p = _driver(await tx.get(_profile(uid)));
      final v = await tx.get(_vault(uid));
      final alias = await tx.get(_alias(id));
      final saved = SavedDriverAccess.fromMap(uid, v.data() ?? {});
      if (saved.pending != null) {
        throw StateError(
          'Existe uma renovação pendente. Continue essa operação primeiro.',
        );
      }
      if (p['ativo'] == false ||
          p['arquivado'] == true ||
          (p['escalaAtualId']?.toString() ?? '').isNotEmpty ||
          p['credencialEmAtualizacao'] == true) {
        throw StateError(
          'O motorista está bloqueado ou possui atribuição. Resolva isso antes de renovar.',
        );
      }
      if (password == saved.password) {
        throw StateError('A nova senha precisa ser diferente da anterior.');
      }
      if (alias.exists &&
          (id != saved.id || alias.data()?['emailAuth'] != saved.email)) {
        throw StateError('Este ID já foi utilizado. Gere outro ID.');
      }
      final pending = PendingDriverAccess(
        operation: operation,
        id: id,
        password: password,
      );
      tx.update(_vault(uid), {
        'pendente': pending.toMap(),
        'atualizadoPor': actor,
        'atualizadoEm': FieldValue.serverTimestamp(),
      });
      if (id != saved.id) {
        tx.set(_alias(id), {'emailAuth': saved.email, 'ativo': false});
      }
      tx.update(_profile(uid), {
        'credencialEmAtualizacao': true,
        'credencialOperacaoId': operation,
        'atualizadoEm': FieldValue.serverTimestamp(),
      });
      _audit(tx, uid, actor, 'renovar_credenciais');
      return SavedDriverAccess(
        uid: uid,
        id: saved.id,
        password: saved.password,
        email: saved.email,
        version: saved.version,
        pending: pending,
      );
    });
    return resume(prepared.uid);
  }

  Future<SavedDriverAccess> resume(String uid) async {
    final actor = await _actor();
    final saved = SavedDriverAccess.fromMap(
      uid,
      (await _vault(uid).get(const GetOptions(source: Source.server))).data() ??
          {},
    );
    final pending = saved.pending;
    if (pending == null) return saved;
    await _idle(uid);
    await account.renew(uid, saved.email, saved.password, pending.password);
    return db.runTransaction<SavedDriverAccess>((tx) async {
      final p = _driver(await tx.get(_profile(uid)));
      final current = SavedDriverAccess.fromMap(
        uid,
        (await tx.get(_vault(uid))).data() ?? {},
      );
      final alias = await tx.get(_alias(pending.id));
      if (current.pending == null &&
          current.id == pending.id &&
          current.password == pending.password) {
        return current;
      }
      if (current.pending?.operation != pending.operation ||
          p['credencialOperacaoId'] != pending.operation ||
          p['credencialEmAtualizacao'] != true ||
          p['ativo'] == false ||
          p['arquivado'] == true ||
          (p['escalaAtualId']?.toString() ?? '').isNotEmpty ||
          (alias.exists && alias.data()?['emailAuth'] != saved.email)) {
        throw StateError(
          'O cadastro mudou. A renovação permanece pendente; solicite revisão.',
        );
      }
      final next = SavedDriverAccess(
        uid: uid,
        id: pending.id,
        password: pending.password,
        email: saved.email,
        version: current.version + 1,
      );
      tx.set(_vault(uid), next.fields(actor));
      if (saved.id != pending.id) {
        tx.set(_alias(saved.id), {'emailAuth': saved.email, 'ativo': false});
      }
      tx.set(_alias(next.id), {'emailAuth': next.email, 'ativo': true});
      tx.update(_profile(uid), {
        'loginId': next.id,
        'qrLoginVersao': next.version,
        'credenciaisRevogadasEm': FieldValue.serverTimestamp(),
        'credencialEmAtualizacao': false,
        'credencialOperacaoId': FieldValue.delete(),
        'atualizadoEm': FieldValue.serverTimestamp(),
      });
      return next;
    });
  }
}
