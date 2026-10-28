import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:coleta_gps/features/tracking/domain/services/geo_routing_service.dart';
import '../tool/saobras_test_route_data.dart';

void main() {
  const service = GeoRoutingService();
  final route = saobrasTestCoordinates.map((p) => LatLng(p[0], p[1])).toList();
  test('circuito fechado tem geometria finita e pontos densificados', () {
    expect(route.first, route.last);
    expect(route.length, 29);
    expect(
      route.every((p) => p.latitude.isFinite && p.longitude.isFinite),
      true,
    );
    expect(service.detalharRota(route).length, greaterThan(route.length));
  });
  test('percurso completo avança sem salto de progresso e termina em 100%', () {
    final dense = service.detalharRota(route);
    var checked = List.filled(dense.length, false);
    var last = -1;
    var progress = 0.0;
    for (final p in dense) {
      final result = service.validarPontoNaRota(
        pontoAtual: p,
        rotaDetalhada: dense,
        pontosConcluidosAtuais: checked,
        ultimoIndiceValidado: last,
      );
      expect(result.foraDaRota, false);
      expect(result.progresso, greaterThanOrEqualTo(progress));
      expect(result.ultimoIndiceValidado - last, lessThanOrEqualTo(2));
      checked = result.pontosConcluidos;
      last = result.ultimoIndiceValidado;
      progress = result.progresso;
    }
    expect(progress, 1);
    expect(checked.every((p) => p), true);
  });
  test('posição distante não valida trechos nem altera progresso', () {
    final dense = service.detalharRota(route);
    final result = service.validarPontoNaRota(
      pontoAtual: const LatLng(-1.44, -48.48),
      rotaDetalhada: dense,
      pontosConcluidosAtuais: List.filled(dense.length, false),
      ultimoIndiceValidado: -1,
    );
    expect(result.foraDaRota, true);
    expect(result.progresso, 0);
    expect(result.ultimoIndiceValidado, -1);
  });
}
