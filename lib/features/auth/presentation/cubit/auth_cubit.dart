import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../services/auth_service.dart';
import 'auth_state.dart';

/// Cubit responsável por orquestrar a lógica de negócio e os estados de autenticação.
class AuthCubit extends Cubit<AuthState> {
  final AuthService _authService;
  final FirebaseFirestore? _customFirestore;

  static final RegExp _emailRegex = RegExp(
    r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
  );

  AuthCubit({
    AuthService? authService,
    FirebaseFirestore? firestore,
  })  : _authService = authService ?? AuthService(),
        _customFirestore = firestore,
        super(const AuthInitial());

  FirebaseFirestore get _firestore =>
      _customFirestore ?? FirebaseFirestore.instance;

  /// Executa o fluxo de autenticação com validação local pré-servidor e leitura da role.
  Future<void> login({
    required String email,
    required String senha,
  }) async {
    final erroValidacao = validarCredenciais(
      email: email,
      senha: senha,
    );

    if (erroValidacao != null) {
      emit(AuthFailure(errorMessage: erroValidacao));
      return;
    }

    emit(const AuthLoading(message: 'Autenticando...'));

    try {
      final usuario = await _authService.login(
        email: email.trim(),
        senha: senha.trim(),
      );

      // Leitura da role (tipo de usuário) no Firestore para Role-Based Routing
      String tipoUsuario = 'motorista';
      String? nome;

      try {
        if (usuario != null) {
          final doc =
              await _firestore.collection('usuarios').doc(usuario.uid).get();
          if (doc.exists) {
            final dados = doc.data();
            tipoUsuario =
                dados?['tipo']?.toString().toLowerCase() ?? 'motorista';
            nome = dados?['nome']?.toString();
          }
        }
      } catch (_) {
        // Fallback seguro se offline ou sem registro no Firestore
      }

      emit(AuthSuccess(
        email: usuario?.email ?? email.trim(),
        userId: usuario?.uid ?? '',
        tipoUsuario: tipoUsuario,
        nome: nome,
        isNewUser: false,
      ));
    } on FirebaseAuthException catch (e) {
      emit(AuthFailure(
        errorMessage: traduzirErroFirebase(e.code),
        errorCode: e.code,
      ));
    } on AuthException catch (e) {
      emit(AuthFailure(
        errorMessage: e.message,
        errorCode: e.code,
      ));
    } catch (e) {
      emit(AuthFailure(
        errorMessage: 'Não foi possível completar o login: $e',
      ));
    }
  }

  /// Executa o fluxo de registro de motorista com validação local pré-servidor.
  Future<void> cadastrar({
    required String email,
    required String senha,
  }) async {
    final erroValidacao = validarCredenciais(
      email: email,
      senha: senha,
    );

    if (erroValidacao != null) {
      emit(AuthFailure(errorMessage: erroValidacao));
      return;
    }

    emit(const AuthLoading(message: 'Criando credencial operacional...'));

    try {
      final usuario = await _authService.cadastrar(
        email: email.trim(),
        senha: senha.trim(),
      );

      emit(AuthSuccess(
        email: usuario?.email ?? email.trim(),
        userId: usuario?.uid ?? '',
        isNewUser: true,
      ));
    } on FirebaseAuthException catch (e) {
      emit(AuthFailure(
        errorMessage: traduzirErroFirebase(e.code),
        errorCode: e.code,
      ));
    } on AuthException catch (e) {
      emit(AuthFailure(
        errorMessage: e.message,
        errorCode: e.code,
      ));
    } catch (e) {
      emit(AuthFailure(
        errorMessage: 'Não foi possível concluir o cadastro: $e',
      ));
    }
  }

  /// Intercepta e traduz códigos de erro do FirebaseAuthException para mensagens humanizadas.
  static String traduzirErroFirebase(String codigo) {
    return AuthService.traduzirErroFirebase(codigo);
  }

  /// Validações síncronas locais para evitar tráfego de rede e chamadas desnecessárias ao Firebase.
  String? validarCredenciais({
    required String email,
    required String senha,
  }) {
    final emailFormatado = email.trim();
    final senhaFormatada = senha.trim();

    if (emailFormatado.isEmpty) {
      return 'Por favor, informe seu e-mail corporativo.';
    }

    if (!_emailRegex.hasMatch(emailFormatado)) {
      return 'Informe um e-mail válido (ex: motorista@urbanalimpa.com).';
    }

    if (senhaFormatada.isEmpty) {
      return 'Por favor, informe sua senha de acesso.';
    }

    if (senhaFormatada.length < 6) {
      return 'A senha precisa ter no mínimo 6 caracteres.';
    }

    return null;
  }

  /// Limpa eventuais estados de erro para nova tentativa.
  void reset() {
    emit(const AuthInitial());
  }
}
