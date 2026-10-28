import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../services/auth_service.dart';
import 'auth_state.dart';
import '../../../../models/driver_credentials.dart';
import '../../../../utils/input_formatters.dart';

/// Cubit responsável por orquestrar a lógica de negócio e os estados de autenticação.
class AuthCubit extends Cubit<AuthState> {
  final AuthService _authService;
  final FirebaseFirestore? _customFirestore;

  static final RegExp _emailRegex = RegExp(
    r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
  );

  AuthCubit({AuthService? authService, FirebaseFirestore? firestore})
    : _authService = authService ?? AuthService(),
      _customFirestore = firestore,
      super(const AuthInitial());

  FirebaseFirestore get _firestore =>
      _customFirestore ?? FirebaseFirestore.instance;

  Future<void> loginWithDriverQr(String payload) async {
    final credential = DriverCredentials.credentialFromQrPayload(payload);
    if (credential == null) {
      emit(const AuthFailure(errorMessage: 'QR Code do crachá inválido.'));
      return;
    }
    await login(
      email: credential.id,
      senha: credential.password,
      allowDriverId: true,
    );
  }

  /// Executa o fluxo de autenticação com validação local pré-servidor e leitura da role.
  Future<void> login({
    required String email,
    required String senha,
    bool allowCpf = false,
    bool allowDriverId = false,
    bool requireProfile = true,
  }) async {
    if (allowDriverId && !email.contains('@')) {
      if (!DriverCredentials.validId(email) ||
          !DriverCredentials.validPin(senha)) {
        emit(
          const AuthFailure(
            errorMessage: 'Informe o ID do crachá e a senha de acesso.',
          ),
        );
        return;
      }
      email = DriverCredentials.authEmail(email);
      senha = senha.trim().toUpperCase();
    }
    final erroValidacao = allowCpf && !email.contains('@')
        ? (!CpfValidator.isValid(email)
              ? 'Informe um CPF válido.'
              : senha.length < 6
              ? 'A senha precisa ter no mínimo 6 caracteres.'
              : null)
        : validarCredenciais(email: email, senha: senha);

    if (erroValidacao != null) {
      emit(AuthFailure(errorMessage: erroValidacao));
      return;
    }

    emit(const AuthLoading(message: 'Autenticando...'));

    try {
      final usuario = await _authService.login(
        email: email.trim(),
        senha: senha,
      );

      // No painel administrativo, a própria árvore da aplicação reage à
      // sessão do Firebase e substitui a tela de login imediatamente. Nesse
      // caso o Cubit pode ser fechado enquanto a autenticação ainda termina.
      if (isClosed) return;

      if (!requireProfile) {
        emit(
          AuthSuccess(
            email: usuario?.email ?? email.trim(),
            userId: usuario?.uid ?? '',
            tipoUsuario: 'admin',
            isNewUser: false,
          ),
        );
        return;
      }

      // Leitura da role (tipo de usuário) no Firestore para Role-Based Routing
      String tipoUsuario = 'cidadao';
      String? nome;

      try {
        if (usuario != null) {
          final doc = await _firestore
              .collection('usuarios')
              .doc(usuario.uid)
              .get();
          if (!doc.exists) {
            throw StateError('Perfil da conta não encontrado.');
          }
          final dados = doc.data();
          tipoUsuario = dados?['tipo']?.toString().toLowerCase() ?? 'cidadao';
          nome = dados?['nome']?.toString();
          if (tipoUsuario == 'motorista' &&
              dados?['credencialEmAtualizacao'] == true) {
            await _authService.sair();
            if (!isClosed) {
              emit(
                const AuthFailure(
                  errorMessage:
                      'O acesso está sendo renovado pela administração. Aguarde o novo crachá.',
                ),
              );
            }
            return;
          }
          if (tipoUsuario == 'motorista' &&
              dados?['credenciaisRevogadasEm'] is Timestamp) {
            final revoked = (dados!['credenciaisRevogadasEm'] as Timestamp)
                .toDate();
            final authTime = (await usuario.getIdTokenResult()).authTime;
            if (dados['credencialEmAtualizacao'] == true ||
                authTime == null ||
                !authTime.isAfter(revoked)) {
              await _authService.sair();
              if (!isClosed) {
                emit(
                  const AuthFailure(
                    errorMessage:
                        'O acesso do motorista foi renovado. Entre novamente com o crachá atual.',
                  ),
                );
              }
              return;
            }
          }
          if (tipoUsuario == 'motorista' &&
              (dados?['ativo'] == false || dados?['arquivado'] == true)) {
            await _authService.sair();
            if (isClosed) return;
            emit(
              const AuthFailure(
                errorMessage:
                    'Conta de motorista desativada. Entre em contato com a administração.',
              ),
            );
            return;
          }
        }
      } catch (_) {
        try {
          await _authService.sair();
        } catch (_) {
          // A falha principal continua explícita mesmo se o logout não responder.
        }
        if (isClosed) return;
        emit(
          const AuthFailure(
            errorMessage:
                'Não foi possível confirmar o perfil desta conta. Confira a conexão e tente novamente.',
          ),
        );
        return;
      }

      if (isClosed) return;
      emit(
        AuthSuccess(
          email: usuario?.email ?? email.trim(),
          userId: usuario?.uid ?? '',
          tipoUsuario: tipoUsuario,
          nome: nome,
          isNewUser: false,
        ),
      );
    } on FirebaseAuthException catch (e) {
      if (isClosed) return;
      emit(
        AuthFailure(
          errorMessage: traduzirErroFirebase(e.code),
          errorCode: e.code,
        ),
      );
    } on AuthException catch (e) {
      if (isClosed) return;
      emit(AuthFailure(errorMessage: e.message, errorCode: e.code));
    } catch (e) {
      if (isClosed) return;
      emit(AuthFailure(errorMessage: 'Não foi possível completar o login: $e'));
    }
  }

  /// Executa o fluxo de registro de cidadão com validação local pré-servidor.
  Future<void> cadastrar({required String email, required String senha}) async {
    final erroValidacao = validarCredenciais(email: email, senha: senha);

    if (erroValidacao != null) {
      emit(AuthFailure(errorMessage: erroValidacao));
      return;
    }

    emit(const AuthLoading(message: 'Criando sua conta...'));

    try {
      final usuario = await _authService.cadastrar(
        email: email.trim(),
        senha: senha,
      );

      emit(
        AuthSuccess(
          email: usuario?.email ?? email.trim(),
          userId: usuario?.uid ?? '',
          isNewUser: true,
        ),
      );
    } on FirebaseAuthException catch (e) {
      emit(
        AuthFailure(
          errorMessage: traduzirErroFirebase(e.code),
          errorCode: e.code,
        ),
      );
    } on AuthException catch (e) {
      emit(AuthFailure(errorMessage: e.message, errorCode: e.code));
    } catch (e) {
      emit(
        AuthFailure(errorMessage: 'Não foi possível concluir o cadastro: $e'),
      );
    }
  }

  /// Intercepta e traduz códigos de erro do FirebaseAuthException para mensagens humanizadas.
  static String traduzirErroFirebase(String codigo) {
    return AuthService.traduzirErroFirebase(codigo);
  }

  /// Validações síncronas locais para evitar tráfego de rede e chamadas desnecessárias ao Firebase.
  String? validarCredenciais({required String email, required String senha}) {
    final emailFormatado = email.trim();
    final senhaFormatada = senha;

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
