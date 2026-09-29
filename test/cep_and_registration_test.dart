import 'dart:convert';
import 'package:coleta_gps/features/registration/presentation/cubit/registration_cubit.dart';
import 'package:coleta_gps/features/registration/presentation/cubit/registration_state.dart';
import 'package:coleta_gps/services/cep_service.dart';
import 'package:coleta_gps/utils/input_formatters.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('CepService - Estratégia de Fallback (BrasilAPI -> ViaCEP)', () {
    test('deve obter endereço da BrasilAPI com sucesso', () async {
      final mockClient = MockClient((request) async {
        if (request.url.host == 'brasilapi.com.br') {
          return http.Response(
            jsonEncode({
              'cep': '01001000',
              'street': 'Praça da Sé',
              'neighborhood': 'Sé',
              'city': 'São Paulo',
              'state': 'SP',
            }),
            200,
          );
        }
        return http.Response('Not Found', 404);
      });

      final service = CepService(client: mockClient);
      final endereco = await service.consultarCep('01001-000');

      expect(endereco, isNotNull);
      expect(endereco!.logradouro, equals('Praça da Sé'));
      expect(endereco.bairro, equals('Sé'));
      expect(endereco.cidade, equals('São Paulo'));
      expect(endereco.uf, equals('SP'));
    });

    test('deve acionar fallback ViaCEP quando BrasilAPI falhar (erro 500)', () async {
      final mockClient = MockClient((request) async {
        if (request.url.host == 'brasilapi.com.br') {
          return http.Response('Internal Server Error', 500);
        }
        if (request.url.host == 'viacep.com.br') {
          return http.Response(
            jsonEncode({
              'cep': '01001-000',
              'logradouro': 'Praça da Sé - Fallback ViaCEP',
              'bairro': 'Sé',
              'localidade': 'São Paulo',
              'uf': 'SP',
            }),
            200,
          );
        }
        return http.Response('Not Found', 404);
      });

      final service = CepService(client: mockClient);
      final endereco = await service.consultarCep('01001000');

      expect(endereco, isNotNull);
      expect(endereco!.logradouro, equals('Praça da Sé - Fallback ViaCEP'));
      expect(endereco.cidade, equals('São Paulo'));
      expect(endereco.uf, equals('SP'));
    });

    test('deve lançar FormatException se o CEP não contiver 8 dígitos', () async {
      final service = CepService();
      expect(
        () => service.consultarCep('123'),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('Validações e Formatadores (CPF, Telefone, CEP)', () {
    test('CpfValidator deve aprovar CPFs matematicamente válidos', () {
      // CPFs válidos conhecidos para testes
      expect(CpfValidator.isValid('52998224725'), isTrue);
      expect(CpfValidator.isValid('529.982.247-25'), isTrue);
    });

    test('CpfValidator deve rejeitar sequências repetidas e CPFs inválidos', () {
      expect(CpfValidator.isValid('11111111111'), isFalse);
      expect(CpfValidator.isValid('00000000000'), isFalse);
      expect(CpfValidator.isValid('12345678900'), isFalse);
      expect(CpfValidator.isValid('123'), isFalse);
    });

    test('CpfInputFormatter formata corretamente com pontos e hífen', () {
      final formatter = CpfInputFormatter();
      const oldVal = TextEditingValue.empty;
      const newVal = TextEditingValue(text: '12345678901');

      final result = formatter.formatEditUpdate(oldVal, newVal);
      expect(result.text, equals('123.456.789-01'));
    });

    test('TelefoneInputFormatter formata corretamente 11 dígitos', () {
      final formatter = TelefoneInputFormatter();
      const oldVal = TextEditingValue.empty;
      const newVal = TextEditingValue(text: '11987654321');

      final result = formatter.formatEditUpdate(oldVal, newVal);
      expect(result.text, equals('(11) 98765-4321'));
    });

    test('CepInputFormatter formata corretamente com hífen', () {
      final formatter = CepInputFormatter();
      const oldVal = TextEditingValue.empty;
      const newVal = TextEditingValue(text: '01001000');

      final result = formatter.formatEditUpdate(oldVal, newVal);
      expect(result.text, equals('01001-000'));
    });
  });

  group('RegistrationCubit - Navegação e Validações das 4 Etapas', () {
    late RegistrationCubit cubit;

    setUp(() {
      cubit = RegistrationCubit();
    });

    tearDown(() {
      cubit.close();
    });

    test('Estado inicial deve iniciar no passo 0 (Dados Pessoais)', () {
      expect(cubit.state.currentStep, equals(0));
      expect(cubit.state.status, equals(RegistrationStatus.initial));
    });

    test('avancarEtapa deve bloquear se Etapa 1 estiver inválida', () {
      cubit.atualizarNome('Carlos'); // apenas 1 nome
      cubit.atualizarCpf('11111111111'); // CPF inválido
      cubit.avancarEtapa();

      expect(cubit.state.currentStep, equals(0));
      expect(cubit.state.errorMessage, isNotNull);
    });

    test('avancarEtapa deve avançar para Etapa 2 quando Etapa 1 for válida', () {
      cubit.atualizarNome('Carlos Alberto da Silva');
      cubit.atualizarCpf('52998224725');
      cubit.avancarEtapa();

      expect(cubit.state.currentStep, equals(1));
      expect(cubit.state.errorMessage, isNull);
    });

    test('avancarEtapa deve bloquear se Etapa 2 tiver e-mail inválido', () {
      cubit.atualizarNome('Carlos Alberto da Silva');
      cubit.atualizarCpf('52998224725');
      cubit.avancarEtapa(); // agora no passo 1

      cubit.atualizarEmail('email_invalido');
      cubit.atualizarTelefone('11999999999');
      cubit.avancarEtapa();

      expect(cubit.state.currentStep, equals(1));
      expect(cubit.state.errorMessage, isNotNull);
    });

    test('voltarEtapa deve decrementar o currentStep preservando os dados', () {
      cubit.atualizarNome('Carlos Alberto da Silva');
      cubit.atualizarCpf('52998224725');
      cubit.avancarEtapa();
      expect(cubit.state.currentStep, equals(1));

      cubit.voltarEtapa();
      expect(cubit.state.currentStep, equals(0));
      expect(cubit.state.nomeCompleto, equals('Carlos Alberto da Silva'));
    });
  });
}
