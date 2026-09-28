import 'dart:math' as math;

import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Resultado imutável da validação de uma posição geográfica na rota.
class RouteValidationResult {
  final bool foraDaRota;
  final int ultimoIndiceValidado;
  final List<bool> pontosConcluidos;
  final double progresso;

  const RouteValidationResult({
    required this.foraDaRota,
    required this.ultimoIndiceValidado,
    required this.pontosConcluidos,
    required this.progresso,
  });
}

/// Serviço de domínio puro para cálculos geoespaciais, interpolação
/// e validação de trajeto de coleta.
class GeoRoutingService {
  static const double distanciaEntrePontosMetros = 20.0;
  static const double toleranciaRotaMetros = 30.0;
  static const double limiteDesvioMetros = 70.0;

  const GeoRoutingService();

  /// Interpola pontos ao longo da rota em passos de [intervaloMetros],
  /// gerando uma malha densa para detecção de progresso preciso.
  List<LatLng> detalharRota(
    List<LatLng> rota, {
    double intervaloMetros = distanciaEntrePontosMetros,
  }) {
    if (rota.isEmpty) return const [];

    final pontos = <LatLng>[];

    for (var i = 0; i < rota.length - 1; i++) {
      final inicio = rota[i];
      final fim = rota[i + 1];

      final distancia = Geolocator.distanceBetween(
        inicio.latitude,
        inicio.longitude,
        fim.latitude,
        fim.longitude,
      );

      final passos = math.max(
        1,
        (distancia / intervaloMetros).ceil(),
      );

      for (var passo = 0; passo < passos; passo++) {
        final fator = passo / passos;

        pontos.add(
          LatLng(
            inicio.latitude + (fim.latitude - inicio.latitude) * fator,
            inicio.longitude + (fim.longitude - inicio.longitude) * fator,
          ),
        );
      }
    }

    pontos.add(rota.last);
    return pontos;
  }

  /// Valida a posição atual do caminhão em relação aos pontos planejados.
  /// Identifica desvios e avança os trechos validados se estiver dentro da tolerância.
  RouteValidationResult validarPontoNaRota({
    required LatLng pontoAtual,
    required List<LatLng> rotaDetalhada,
    required List<bool> pontosConcluidosAtuais,
    required int ultimoIndiceValidado,
  }) {
    if (rotaDetalhada.isEmpty || pontosConcluidosAtuais.isEmpty) {
      return RouteValidationResult(
        foraDaRota: false,
        ultimoIndiceValidado: ultimoIndiceValidado,
        pontosConcluidos: pontosConcluidosAtuais,
        progresso: 0.0,
      );
    }

    final proximo = _encontrarIndiceMaisProximoAdiante(
      pontoAtual,
      rotaDetalhada,
      ultimoIndiceValidado,
    );

    // Se a menor distância até a rota à frente exceder o limite -> Veículo em desvio
    if (proximo.value > limiteDesvioMetros) {
      return RouteValidationResult(
        foraDaRota: true,
        ultimoIndiceValidado: ultimoIndiceValidado,
        pontosConcluidos: pontosConcluidosAtuais,
        progresso: calcularProgresso(pontosConcluidosAtuais),
      );
    }

    final novaLista = List<bool>.from(pontosConcluidosAtuais);
    var novoUltimoIndice = ultimoIndiceValidado;

    // Se estiver a menos da tolerância de um ponto à frente, valida os trechos
    if (proximo.value <= toleranciaRotaMetros &&
        proximo.key > ultimoIndiceValidado) {
      final inicio = math.max(0, ultimoIndiceValidado + 1);
      for (var i = inicio; i <= proximo.key; i++) {
        novaLista[i] = true;
      }
      novoUltimoIndice = proximo.key;
    }

    return RouteValidationResult(
      foraDaRota: false,
      ultimoIndiceValidado: novoUltimoIndice,
      pontosConcluidos: novaLista,
      progresso: calcularProgresso(novaLista),
    );
  }

  MapEntry<int, double> _encontrarIndiceMaisProximoAdiante(
    LatLng atual,
    List<LatLng> rotaDetalhada,
    int ultimoIndiceValidado,
  ) {
    var indice = math.max(0, ultimoIndiceValidado);
    var menorDistancia = double.infinity;

    for (var i = indice; i < rotaDetalhada.length; i++) {
      final ponto = rotaDetalhada[i];

      final distancia = Geolocator.distanceBetween(
        atual.latitude,
        atual.longitude,
        ponto.latitude,
        ponto.longitude,
      );

      if (distancia < menorDistancia) {
        menorDistancia = distancia;
        indice = i;
      }
    }

    return MapEntry(indice, menorDistancia);
  }

  double calcularProgresso(List<bool> pontosConcluidos) {
    if (pontosConcluidos.isEmpty) return 0.0;
    final concluidos = pontosConcluidos.where((c) => c).length;
    return concluidos / pontosConcluidos.length;
  }

  /// Gera rotas de teste baseadas nas coordenadas iniciais e no bairro.
  List<LatLng> gerarRotaTestePorBairro(
    LatLng base,
    String bairro,
  ) {
    final nome = bairro.toLowerCase();

    if (nome.contains('cidade')) {
      return [
        base,
        LatLng(base.latitude + .0005, base.longitude + .0002),
        LatLng(base.latitude + .0010, base.longitude + .0010),
        LatLng(base.latitude + .0003, base.longitude + .0018),
        LatLng(base.latitude - .0005, base.longitude + .0014),
        LatLng(base.latitude - .0008, base.longitude + .0004),
      ];
    }

    if (nome.contains('ponta')) {
      return [
        base,
        LatLng(base.latitude + .0003, base.longitude - .0005),
        LatLng(base.latitude + .0011, base.longitude - .0002),
        LatLng(base.latitude + .0014, base.longitude + .0008),
        LatLng(base.latitude + .0005, base.longitude + .0015),
        LatLng(base.latitude - .0004, base.longitude + .0010),
      ];
    }

    if (nome.contains('flores')) {
      return [
        base,
        LatLng(base.latitude - .0004, base.longitude),
        LatLng(base.latitude - .0008, base.longitude + .0008),
        LatLng(base.latitude - .0002, base.longitude + .0015),
        LatLng(base.latitude + .0006, base.longitude + .0013),
        LatLng(base.latitude + .0008, base.longitude + .0004),
      ];
    }

    return [
      base,
      LatLng(base.latitude + .0008, base.longitude),
      LatLng(base.latitude + .0012, base.longitude + .0008),
      LatLng(base.latitude + .0008, base.longitude + .0015),
      LatLng(base.latitude, base.longitude + .0017),
      LatLng(base.latitude - .0006, base.longitude + .0010),
      LatLng(base.latitude - .0004, base.longitude + .0002),
    ];
  }
}
