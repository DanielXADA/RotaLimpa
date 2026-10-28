import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:coleta_gps/models/route_guidance.dart';

void main() {
  const start = LatLng(0, 0),
      corner = LatLng(.001, 0),
      right = LatLng(.001, .001),
      left = LatLng(.001, -.001);
  test('curva à direita usa distância pelo percurso', () {
    final result = RouteGuidance.calculate([
      start,
      corner,
      right,
    ], const LatLng(.0002, 0));
    expect(result.direction, RouteDirection.right);
    expect(result.distance, closeTo(89, 2));
    expect(result.remaining, closeTo(200, 3));
  });
  test('curva à esquerda e trecho já ultrapassado', () {
    expect(
      RouteGuidance.calculate([start, corner, left], start).direction,
      RouteDirection.left,
    );
    expect(
      RouteGuidance.calculate([
        start,
        corner,
        right,
      ], const LatLng(.001, .0005)).direction,
      RouteDirection.straight,
    );
  });
  test('rua vizinha e desvio não geram instrução de curva', () {
    expect(
      RouteGuidance.calculate([
        start,
        corner,
        right,
      ], const LatLng(.0002, .0005)).direction,
      RouteDirection.unavailable,
    );
    expect(
      RouteGuidance.calculate(
        [start, corner, right],
        start,
        deviated: true,
      ).direction,
      RouteDirection.unavailable,
    );
  });
  test('cruzamento com duas passagens não presume o avanço', () {
    expect(
      RouteGuidance.calculate([
        const LatLng(-.001, 0),
        const LatLng(.001, 0),
        const LatLng(0, -.001),
        const LatLng(0, .001),
      ], start).direction,
      RouteDirection.unavailable,
    );
  });
  test('fim próximo, rota vazia e vértices repetidos', () {
    expect(
      RouteGuidance.calculate([start, corner, right], right).direction,
      RouteDirection.end,
    );
    expect(
      RouteGuidance.calculate([], start).direction,
      RouteDirection.unavailable,
    );
    expect(
      RouteGuidance.calculate([start, start], start).direction,
      RouteDirection.unavailable,
    );
  });
}
