import 'package:flutter_test/flutter_test.dart';
import 'package:coleta_gps/features/auth/auth.dart';
import 'package:coleta_gps/models/driver_credentials.dart';
import 'auth_cubit_test.dart' show FakeAuthService;

void main() {
  test('credencial gerada usa ID estável e senha alfanumérica de 8 posições', () {
    final id = DriverCredentials.generateId();
    final password = DriverCredentials.generatePassword();
    expect(DriverCredentials.validId(id), isTrue);
    expect(password, hasLength(8));
    expect(DriverCredentials.validPin(password), isTrue);
  });
  test('QR carrega exatamente o ID e a senha do crachá', () {
    const id = 'RL-A1B2C3D4E5F6';
    const password = 'ABCD2345';
    final parsed = DriverCredentials.credentialFromQrPayload(
      DriverCredentials.qrPayload(id, password),
    );
    expect(parsed?.id, id);
    expect(parsed?.password, password);
    expect(
      DriverCredentials.credentialFromQrPayload('https://example.test'),
      isNull,
    );
  });
  test(
    'ID do crachá encaminha o PIN ao Firebase sem consultar dados públicos',
    () async {
      String? account, secret;
      final cubit = AuthCubit(
        authService: FakeAuthService(
          onLogin: (email, senha) async {
            account = email;
            secret = senha;
            return null;
          },
        ),
      );
      await cubit.login(
        email: 'rl-a1b2c3d4e5f6',
        senha: '01234567',
        allowDriverId: true,
      );
      expect(account, 'rl-a1b2c3d4e5f6@motoristas.rotalimpa.internal');
      expect(secret, '01234567');
      await cubit.close();
    },
  );
  test('ID sozinho e PIN curto não iniciam autenticação', () async {
    var calls = 0;
    final cubit = AuthCubit(
      authService: FakeAuthService(
        onLogin: (_, _) async {
          calls++;
          return null;
        },
      ),
    );
    await cubit.login(email: 'RL-A1B2C3D4E5F6', senha: '', allowDriverId: true);
    expect(cubit.state, isA<AuthFailure>());
    await cubit.login(
      email: 'RL-A1B2C3D4E5F6',
      senha: '1234567',
      allowDriverId: true,
    );
    expect(calls, 0);
    await cubit.close();
  });
  test('crachá não é aceito como CPF no produto cidadão', () async {
    var calls = 0;
    final cubit = AuthCubit(
      authService: FakeAuthService(
        onLogin: (_, _) async {
          calls++;
          return null;
        },
      ),
    );
    await cubit.login(email: 'RL-A1B2C3D4E5F6', senha: '12345678');
    expect(calls, 0);
    await cubit.close();
  });
}
