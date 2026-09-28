import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:coleta_gps/features/tracking/domain/services/geo_routing_service.dart';

void main() {
  late GeoRoutingService geoService;

  setUp(() {
    geoService = const GeoRoutingService();
  });

  group('GeoRoutingService - Interpolação e Detalhamento', () {
    test('deve retornar lista vazia se rota fornecida for vazia', () {
      final resultado = geoService.detalharRota([]);
      expect(resultado, isEmpty);
    });

    test('deve interpolar pontos com espaçamento regular entre dois pontos distantes', () {
      const p1 = LatLng(-3.119027, -60.021731);
      const p2 = LatLng(-3.120027, -60.021731); // ~111 metros ao sul

      final detalhada = geoService.detalharRota([p1, p2], intervaloMetros: 20);

      // 111m / 20m = ceil(5.55) = 6 passos + último ponto = 7 pontos
      expect(detalhada.length, greaterThan(2));
      expect(detalhada.first, equals(p1));
      expect(detalhada.last, equals(p2));
    });
  });

  group('GeoRoutingService - Validação de Rota e Desvios', () {
    const p1 = LatLng(-3.119000, -60.021000);
    const p2 = LatLng(-3.119100, -60.021000);
    const p3 = LatLng(-3.119200, -60.021000);
    final rota = [p1, p2, p3];

    test('deve validar ponto se estiver dentro da tolerância de 30 metros', () {
      final pontosConcluidos = [false, false, false];

      final resultado = geoService.validarPontoNaRota(
        pontoAtual: p1,
        rotaDetalhada: rota,
        pontosConcluidosAtuais: pontosConcluidos,
        ultimoIndiceValidado: -1,
      );

      expect(resultado.foraDaRota, isFalse);
      expect(resultado.ultimoIndiceValidado, equals(0));
      expect(resultado.pontosConcluidos[0], isTrue);
      expect(resultado.progresso, closeTo(1 / 3, 0.01));
    });

    test('deve marcar foraDaRota como true se a distância exceder 70 metros', () {
      const pontoDistante = LatLng(-3.130000, -60.021000); // ~1.2 km de distância
      final pontosConcluidos = [false, false, false];

      final resultado = geoService.validarPontoNaRota(
        pontoAtual: pontoDistante,
        rotaDetalhada: rota,
        pontosConcluidosAtuais: pontosConcluidos,
        ultimoIndiceValidado: -1,
      );

      expect(resultado.foraDaRota, isTrue);
      expect(resultado.ultimoIndiceValidado, equals(-1));
    });
  });

  group('GeoRoutingService - Cálculo de Progresso', () {
    test('deve retornar 0.0 se lista de concluídos for vazia', () {
      expect(geoService.calcularProgresso([]), equals(0.0));
    });

    test('deve calcular porcentagem correta', () {
      expect(geoService.calcularProgresso([true, true, false, false]), equals(0.5));
      expect(geoService.calcularProgresso([true, true, true, true]), equals(1.0));
    });
  });
}
