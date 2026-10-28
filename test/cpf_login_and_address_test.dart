import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:coleta_gps/services/cpf_login_client.dart';
import 'package:coleta_gps/services/auth_service.dart';
import 'package:coleta_gps/models/citizen_address.dart';

void main() {
  test('Endereço de Belém fornece bairro sem pedir nova escolha', () {
    expect(
      registeredNeighborhood({
        'endereco': {'bairro': ' São Brás ', 'cidade': 'Belém', 'uf': 'PA'},
      }),
      'São Brás',
    );
    expect(neighborhoodKey(' SÃO  BRÁS '), neighborhoodKey('sao bras'));
    expect(
      registeredNeighborhood({
        'endereco': {'bairro': 'Centro', 'cidade': 'Outra cidade', 'uf': 'PA'},
      }),
      isNull,
    );
    expect(registeredNeighborhood({'endereco': {}}), isNull);
  });
  test(
    'CPF normalizado e senha preservada são enviados apenas ao endpoint HTTPS',
    () async {
      final client = MockClient((request) async {
        final data = jsonDecode(request.body);
        expect(data['cpf'], '52998224725');
        expect(data['password'], ' senha ');
        return http.Response('{"customToken":"test-token"}', 200);
      });
      expect(
        await CpfLoginClient(
          client: client,
          endpoint: 'https://example.test/cpf',
        ).authenticate('529.982.247-25', ' senha '),
        'test-token',
      );
    },
  );
  test('Endpoint ausente ou sem HTTPS não envia credenciais', () async {
    var requests = 0;
    final client = MockClient((_) async {
      requests++;
      return http.Response('', 500);
    });
    for (final endpoint in ['', 'http://example.test']) {
      await expectLater(
        CpfLoginClient(
          client: client,
          endpoint: endpoint,
        ).authenticate('52998224725', 'senha123'),
        throwsA(isA<AuthException>()),
      );
    }
    expect(requests, 0);
  });
  test('CPF errado, limite e resposta inválida falham sem token', () async {
    for (final status in [401, 429, 500, 200]) {
      final client = MockClient((_) async => http.Response('{}', status));
      await expectLater(
        CpfLoginClient(
          client: client,
          endpoint: 'https://example.test',
        ).authenticate('52998224725', 'senha123'),
        throwsA(isA<AuthException>()),
      );
    }
  });
}
