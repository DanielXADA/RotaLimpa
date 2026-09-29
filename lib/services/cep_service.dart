import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

/// Modelo de dados representativo de um endereço consultado por CEP.
class CepAddress {
  final String cep;
  final String logradouro;
  final String bairro;
  final String cidade;
  final String uf;

  const CepAddress({
    required this.cep,
    required this.logradouro,
    required this.bairro,
    required this.cidade,
    required this.uf,
  });

  factory CepAddress.fromBrasilApi(Map<String, dynamic> json) {
    return CepAddress(
      cep: (json['cep'] ?? '').toString(),
      logradouro: (json['street'] ?? '').toString(),
      bairro: (json['neighborhood'] ?? '').toString(),
      cidade: (json['city'] ?? '').toString(),
      uf: (json['state'] ?? '').toString(),
    );
  }

  factory CepAddress.fromViaCep(Map<String, dynamic> json) {
    return CepAddress(
      cep: (json['cep'] ?? '').toString(),
      logradouro: (json['logradouro'] ?? '').toString(),
      bairro: (json['bairro'] ?? '').toString(),
      cidade: (json['localidade'] ?? '').toString(),
      uf: (json['uf'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'cep': cep,
      'logradouro': logradouro,
      'bairro': bairro,
      'cidade': cidade,
      'uf': uf,
    };
  }
}

/// Serviço de consulta de CEP corporativo com estratégia de Provedor com Fallback:
/// 1. BrasilAPI (CDN Cloudflare de alta velocidade)
/// 2. ViaCEP (Fallback histórico tradicional de altíssima confiabilidade)
class CepService {
  final http.Client _client;

  CepService({http.Client? client}) : _client = client ?? http.Client();

  /// Consulta os dados de endereço a partir de um CEP formatado ou puro.
  Future<CepAddress?> consultarCep(String cep) async {
    final cepLimpo = cep.replaceAll(RegExp(r'\D'), '');

    if (cepLimpo.length != 8) {
      throw const FormatException('O CEP deve conter exatamente 8 dígitos.');
    }

    // 1. Tentativa Primária: BrasilAPI
    try {
      final response = await _client
          .get(
            Uri.parse('https://brasilapi.com.br/api/cep/v2/$cepLimpo'),
          )
          .timeout(const Duration(seconds: 3));

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        return CepAddress.fromBrasilApi(data);
      }
    } catch (_) {
      // Ignora falha na BrasilAPI e tenta imediatamente o fallback ViaCEP
    }

    // 2. Tentativa de Fallback: ViaCEP
    try {
      final response = await _client
          .get(
            Uri.parse('https://viacep.com.br/ws/$cepLimpo/json/'),
          )
          .timeout(const Duration(seconds: 3));

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        if (data['erro'] == true || data['erro'] == 'true') {
          return null; // CEP não localizado na base nacional
        }
        return CepAddress.fromViaCep(data);
      }
    } catch (_) {
      return null;
    }

    return null;
  }
}
