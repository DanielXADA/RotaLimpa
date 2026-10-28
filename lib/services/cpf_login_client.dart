import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/config/env.dart';
import '../utils/input_formatters.dart';
import 'auth_service.dart';

class CpfLoginClient {
  CpfLoginClient({this.client, String? endpoint})
    : endpoint = endpoint ?? Env.cpfLoginEndpoint;
  final http.Client? client;
  final String endpoint;
  Future<String> authenticate(String cpf, String password) async {
    if (!CpfValidator.isValid(cpf)) {
      throw const AuthException('Informe um CPF válido.');
    }
    final uri = Uri.tryParse(endpoint);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      throw const AuthException(
        'O acesso por CPF ainda não foi ativado. Entre com seu e-mail.',
      );
    }
    final transport = client ?? http.Client();
    try {
      final response = await transport
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'cpf': cpf.replaceAll(RegExp(r'\D'), ''),
              'password': password,
            }),
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode == 401) {
        throw const AuthException(
          'CPF ou senha incorretos.',
          code: 'invalid-credential',
        );
      }
      if (response.statusCode == 429) {
        throw const AuthException(
          'Muitas tentativas. Aguarde antes de tentar novamente.',
          code: 'too-many-requests',
        );
      }
      if (response.statusCode != 200) {
        throw const AuthException(
          'Não foi possível entrar por CPF. Tente novamente ou use seu e-mail.',
        );
      }
      final data = jsonDecode(response.body);
      if (data is! Map ||
          data['customToken'] is! String ||
          (data['customToken'] as String).isEmpty) {
        throw const FormatException();
      }
      return data['customToken'] as String;
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException(
        'Não foi possível entrar por CPF. Tente novamente ou use seu e-mail.',
      );
    } finally {
      if (client == null) transport.close();
    }
  }
}
