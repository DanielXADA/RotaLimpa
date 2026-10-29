import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Sessão isolada: nunca substitui a conta administrativa conectada.
class DriverCredentialAccount {
  Future<void> _withAccount(
    String uid,
    String email,
    String password,
    Future<void> Function(User) action,
  ) async {
    final app = await Firebase.initializeApp(
      name: 'credencial-${DateTime.now().microsecondsSinceEpoch}',
      options: Firebase.app().options,
    );
    final auth = FirebaseAuth.instanceFor(app: app);
    try {
      if (kIsWeb) await auth.setPersistence(Persistence.NONE);
      final user = (await auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      )).user;
      if (user == null || user.uid != uid) {
        throw StateError('A senha não corresponde a este motorista.');
      }
      await action(user);
    } finally {
      try {
        await auth.signOut();
      } finally {
        await app.delete();
      }
    }
  }

  Future<void> verify(String uid, String email, String password) =>
      _withAccount(uid, email, password, (_) async {});
  Future<void> erase(String uid, String email, String password) async {
    if (uid == FirebaseAuth.instance.currentUser?.uid) {
      throw StateError(
        'A conta administrativa conectada não pode ser excluída.',
      );
    }
    await _withAccount(uid, email, password, (user) async {
      final token = await user.getIdTokenResult();
      if (token.claims?['admin'] == true) {
        throw StateError(
          'Contas administrativas não podem ser excluídas pela Lixeira de motoristas.',
        );
      }
      await user.delete();
    });
  }

  Future<void> renew(
    String uid,
    String email,
    String oldPassword,
    String newPassword,
  ) async {
    try {
      await _withAccount(
        uid,
        email,
        oldPassword,
        (user) => user.updatePassword(newPassword),
      );
    } on FirebaseAuthException catch (error) {
      if (![
        'wrong-password',
        'invalid-credential',
        'invalid-login-credentials',
      ].contains(error.code)) {
        rethrow;
      }
      // Uma resposta pode ter se perdido após o Auth aceitar a alteração.
      // A senha pendente já está no cofre e não é gerada de novo na retomada.
      await verify(uid, email, newPassword);
    }
    await verify(uid, email, newPassword);
  }
}
