import 'package:coleta_gps/features/auth/auth.dart';
import 'package:coleta_gps/services/auth_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AuthService - Tradução Humanizada de Erros', () {
    test('deve traduzir email-already-in-use para mensagem amigável', () {
      final mensagem = AuthService.traduzirErroFirebase('email-already-in-use');
      expect(
        mensagem,
        equals('Este e-mail já está cadastrado. Tente fazer login.'),
      );
    });

    test('deve traduzir invalid-credential e wrong-password corretamente', () {
      final msg1 = AuthService.traduzirErroFirebase('invalid-credential');
      final msg2 = AuthService.traduzirErroFirebase('wrong-password');
      expect(msg1, equals('E-mail ou senha incorretos.'));
      expect(msg2, equals('E-mail ou senha incorretos.'));
    });

    test('deve traduzir user-not-found corretamente', () {
      final mensagem = AuthService.traduzirErroFirebase('user-not-found');
      expect(
        mensagem,
        equals('Usuário não encontrado. Verifique o e-mail ou crie uma conta.'),
      );
    });

    test('deve traduzir network-request-failed corretamente', () {
      final mensagem = AuthService.traduzirErroFirebase('network-request-failed');
      expect(
        mensagem,
        equals('Falha de conexão. Verifique seu sinal de internet.'),
      );
    });
  });

  group('AuthCubit - Validação Local Prévia', () {
    late AuthCubit cubit;

    setUp(() {
      cubit = AuthCubit();
    });

    tearDown(() {
      cubit.close();
    });

    test('deve reprovar e-mail em branco', () {
      final erro = cubit.validarCredenciais(email: '', senha: '123456');
      expect(erro, contains('informe seu e-mail corporativo'));
    });

    test('deve reprovar formato de e-mail inválido', () {
      final erro = cubit.validarCredenciais(email: 'motorista_invalido', senha: '123456');
      expect(erro, contains('Informe um e-mail válido'));
    });

    test('deve reprovar senha vazia', () {
      final erro = cubit.validarCredenciais(email: 'motorista@urbana.com', senha: '');
      expect(erro, contains('informe sua senha de acesso'));
    });

    test('deve reprovar senha com menos de 6 caracteres', () {
      final erro = cubit.validarCredenciais(email: 'motorista@urbana.com', senha: '12345');
      expect(erro, contains('mínimo 6 caracteres'));
    });

    test('deve aprovar credenciais válidas', () {
      final erro = cubit.validarCredenciais(email: 'motorista@urbana.com', senha: '123456');
      expect(erro, isNull);
    });

    test('login com dados inválidos emite AuthFailure imediatamente sem acionar rede', () async {
      await cubit.login(email: 'invalido', senha: '12');

      expect(cubit.state, isA<AuthFailure>());
      final failure = cubit.state as AuthFailure;
      expect(failure.errorMessage, contains('Informe um e-mail válido'));
    });
  });
}
