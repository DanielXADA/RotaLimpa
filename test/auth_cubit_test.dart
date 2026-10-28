import 'package:coleta_gps/features/auth/auth.dart';
import 'package:coleta_gps/services/auth_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeAuthService extends AuthService {
  final Future<User?> Function(String email, String senha)? onLogin;
  final Future<User?> Function(String email, String senha)? onCadastrar;

  FakeAuthService({this.onLogin, this.onCadastrar});

  @override
  Future<User?> login({required String email, required String senha}) async {
    await Future.delayed(const Duration(milliseconds: 10));
    if (onLogin != null) {
      return onLogin!(email, senha);
    }
    return null;
  }

  @override
  Future<User?> cadastrar({
    required String email,
    required String senha,
  }) async {
    await Future.delayed(const Duration(milliseconds: 10));
    if (onCadastrar != null) {
      return onCadastrar!(email, senha);
    }
    return null;
  }
}

void main() {
  test('login preserva espaços que fazem parte da senha', () async {
    String? recebida;
    final cubit = AuthCubit(
      authService: FakeAuthService(
        onLogin: (email, senha) async {
          recebida = senha;
          return null;
        },
      ),
    );
    await cubit.login(email: 'motorista@example.com', senha: ' senha123 ');
    expect(recebida, ' senha123 ');
    await cubit.close();
  });

  test(
    'login não emite depois que a tela fecha durante a autenticação',
    () async {
      final cubit = AuthCubit(authService: FakeAuthService());

      final login = cubit.login(
        email: 'administracao@urbanalimpa.com',
        senha: 'senhaValida123',
        requireProfile: false,
      );
      await cubit.close();

      await expectLater(login, completes);
    },
  );
  group('AuthService & AuthCubit - Tradução Humanizada de Erros', () {
    test('deve traduzir email-already-in-use para mensagem amigável', () {
      final mensagem = AuthService.traduzirErroFirebase('email-already-in-use');
      expect(
        mensagem,
        equals('Este e-mail já está cadastrado. Tente fazer login.'),
      );
      expect(
        AuthCubit.traduzirErroFirebase('email-already-in-use'),
        equals(mensagem),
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
      final mensagem = AuthService.traduzirErroFirebase(
        'network-request-failed',
      );
      expect(
        mensagem,
        equals('Falha de conexão. Verifique seu sinal de internet.'),
      );
    });

    test('deve traduzir channel-error para campos obrigatórios', () {
      final mensagem = AuthService.traduzirErroFirebase('channel-error');
      expect(mensagem, contains('preencha todos os campos obrigatórios'));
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
      final erro = cubit.validarCredenciais(
        email: 'motorista_invalido',
        senha: '123456',
      );
      expect(erro, contains('Informe um e-mail válido'));
    });

    test('deve reprovar senha vazia', () {
      final erro = cubit.validarCredenciais(
        email: 'motorista@urbana.com',
        senha: '',
      );
      expect(erro, contains('informe sua senha de acesso'));
    });

    test('deve reprovar senha com menos de 6 caracteres', () {
      final erro = cubit.validarCredenciais(
        email: 'motorista@urbana.com',
        senha: '12345',
      );
      expect(erro, contains('mínimo 6 caracteres'));
    });

    test('deve aprovar credenciais válidas', () {
      final erro = cubit.validarCredenciais(
        email: 'motorista@urbana.com',
        senha: '123456',
      );
      expect(erro, isNull);
    });

    test(
      'login com dados inválidos emite AuthFailure imediatamente sem acionar rede',
      () async {
        await cubit.login(email: 'invalido', senha: '12');

        expect(cubit.state, isA<AuthFailure>());
        final failure = cubit.state as AuthFailure;
        expect(failure.errorMessage, contains('Informe um e-mail válido'));
      },
    );

    test(
      'cadastrar com dados inválidos emite AuthFailure imediatamente sem acionar rede',
      () async {
        await cubit.cadastrar(email: '', senha: '12');

        expect(cubit.state, isA<AuthFailure>());
        final failure = cubit.state as AuthFailure;
        expect(
          failure.errorMessage,
          contains('informe seu e-mail corporativo'),
        );
      },
    );

    test('reset deve retornar o estado para AuthInitial', () async {
      await cubit.login(email: '', senha: '');
      expect(cubit.state, isA<AuthFailure>());

      cubit.reset();
      expect(cubit.state, isA<AuthInitial>());
    });
  });

  group('AuthCubit - Interceptação de Exceções do Firebase', () {
    test(
      'deve interceptar FirebaseAuthException (email-already-in-use) no cadastro e traduzir',
      () async {
        final fakeAuth = FakeAuthService(
          onCadastrar: (email, senha) async {
            throw FirebaseAuthException(code: 'email-already-in-use');
          },
        );

        final cubit = AuthCubit(authService: fakeAuth);

        await cubit.cadastrar(
          email: 'motorista@urbanalimpa.com',
          senha: 'senhaSegura123',
        );

        expect(cubit.state, isA<AuthFailure>());
        final failure = cubit.state as AuthFailure;
        expect(
          failure.errorMessage,
          equals('Este e-mail já está cadastrado. Tente fazer login.'),
        );
        expect(failure.errorCode, equals('email-already-in-use'));

        await cubit.close();
      },
    );

    test(
      'deve interceptar FirebaseAuthException (invalid-credential) no login e traduzir',
      () async {
        final fakeAuth = FakeAuthService(
          onLogin: (email, senha) async {
            throw FirebaseAuthException(code: 'invalid-credential');
          },
        );

        final cubit = AuthCubit(authService: fakeAuth);

        await cubit.login(
          email: 'motorista@urbanalimpa.com',
          senha: 'senhaIncorreta123',
        );

        expect(cubit.state, isA<AuthFailure>());
        final failure = cubit.state as AuthFailure;
        expect(failure.errorMessage, equals('E-mail ou senha incorretos.'));
        expect(failure.errorCode, equals('invalid-credential'));

        await cubit.close();
      },
    );

    test(
      'deve emitir AuthLoading e em seguida AuthSuccess no login bem-sucedido',
      () async {
        final fakeAuth = FakeAuthService(onLogin: (email, senha) async => null);

        final cubit = AuthCubit(authService: fakeAuth);

        final expectation = expectLater(
          cubit.stream,
          emitsInOrder([isA<AuthLoading>(), isA<AuthSuccess>()]),
        );

        await cubit.login(
          email: 'motorista@urbanalimpa.com',
          senha: 'senhaValida123',
        );

        await expectation;
        expect(cubit.state, isA<AuthSuccess>());
        final success = cubit.state as AuthSuccess;
        expect(success.email, equals('motorista@urbanalimpa.com'));

        await cubit.close();
      },
    );
  });
}
