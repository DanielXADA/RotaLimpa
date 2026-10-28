import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'cpf_login_client.dart';
import 'driver_login_resolver.dart';
import '../models/driver_credentials.dart';

/// Exceção de autenticação com mensagem humanizada pronta para exibição ao usuário.
class AuthException implements Exception {
  final String message;
  final String? code;

  const AuthException(this.message, {this.code});

  @override
  String toString() => message;
}

/// Serviço corporativo de autenticação integrado ao Firebase Auth e Cloud Firestore.
class AuthService {
  final FirebaseAuth? _customAuth;
  final FirebaseFirestore? _customFirestore;

  AuthService({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _customAuth = auth,
      _customFirestore = firestore;

  FirebaseAuth get _auth => _customAuth ?? FirebaseAuth.instance;
  FirebaseFirestore get _firestore =>
      _customFirestore ?? FirebaseFirestore.instance;

  User? get usuarioAtual => _auth.currentUser;

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Autentica um usuário existente com e-mail e senha.
  Future<User?> login({required String email, required String senha}) async {
    try {
      if (!email.contains('@')) {
        final token = await CpfLoginClient().authenticate(email, senha);
        return (await _auth.signInWithCustomToken(token)).user;
      }
      var accountEmail = email.trim();
      if (accountEmail.toLowerCase().endsWith('@${DriverCredentials.domain}')) {
        final id = accountEmail.split('@').first.toUpperCase();
        accountEmail = await DriverLoginResolver(
          firestore: _firestore,
        ).resolve(id);
      }
      final credencial = await _auth.signInWithEmailAndPassword(
        email: accountEmail,
        password: senha,
      );
      return credencial.user;
    } on FirebaseAuthException {
      rethrow;
    } on FormatException catch (e) {
      throw AuthException(e.message, code: 'invalid-driver-id');
    } on FirebaseException {
      throw const AuthException(
        'Não foi possível conferir o ID do motorista. Verifique a conexão e tente novamente.',
      );
    } catch (e) {
      if (e is AuthException) rethrow;
      throw AuthException('Erro inesperado ao realizar login: $e');
    }
  }

  /// Cadastra um novo cidadão no Firebase Auth e registra perfil no Firestore.
  Future<User?> cadastrar({
    required String email,
    required String senha,
  }) async {
    try {
      final credencial = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: senha,
      );

      final usuario = credencial.user;

      if (usuario == null) {
        throw const AuthException(
          'Não foi possível inicializar os dados do usuário.',
        );
      }

      await _firestore.collection('usuarios').doc(usuario.uid).set({
        'uid': usuario.uid,
        'email': usuario.email,
        'tipo': 'cidadao',
        'rotaAtualId': null,
        'criadoEm': FieldValue.serverTimestamp(),
      });

      return usuario;
    } on FirebaseAuthException {
      rethrow;
    } catch (e) {
      if (e is AuthException) rethrow;
      throw AuthException('Erro inesperado ao cadastrar usuário: $e');
    }
  }

  /// Encerra a sessão ativa do usuário.
  Future<void> sair() async {
    await _auth.signOut();
  }

  /// Tradução centralizada de códigos de erro do Firebase Auth para português humanizado.
  static String traduzirErroFirebase(String codigo) {
    switch (codigo) {
      case 'email-already-in-use':
        return 'Este e-mail já está cadastrado. Tente fazer login.';
      case 'invalid-credential':
      case 'wrong-password':
        return 'E-mail ou senha incorretos.';
      case 'user-not-found':
        return 'Usuário não encontrado. Verifique o e-mail ou crie uma conta.';
      case 'invalid-email':
        return 'O formato do e-mail é inválido.';
      case 'user-disabled':
        return 'Este usuário foi desativado. Contate o administrador.';
      case 'too-many-requests':
        return 'Muitas tentativas malsucedidas. Aguarde alguns instantes e tente novamente.';
      case 'network-request-failed':
        return 'Falha de conexão. Verifique seu sinal de internet.';
      case 'weak-password':
        return 'A senha é muito fraca. Utilize no mínimo 6 caracteres.';
      case 'operation-not-allowed':
        return 'Operação não permitida pelo servidor.';
      case 'channel-error':
        return 'Por favor, preencha todos os campos obrigatórios.';
      case 'requires-recent-login':
        return 'Esta operação requer autenticação recente. Faça login novamente.';
      default:
        return 'Falha na autenticação ($codigo). Tente novamente.';
    }
  }
}
