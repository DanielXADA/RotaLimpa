import 'dart:convert';
import 'package:coleta_gps/models/map_test_course.dart';
import 'package:coleta_gps/features/tracking/domain/models/telemetry_point.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:coleta_gps/models/citizen_pickup_point.dart';
import 'package:coleta_gps/models/belem_boundary.dart';
import 'package:coleta_gps/models/citizen_address.dart';

void main() {
  test('simulação associa ponto salvo na rua mesmo com celular fora dela', () {
    final now = DateTime.utc(2026, 10, 8);
    final course = MapTestCourse(
      name: 'Ensaio',
      reviewed: true,
      points: [const LatLng(-1.45, -48.46), const LatLng(-1.45, -48.459)],
      neighbors: [],
    );
    final saved = CitizenPickupPoint(const LatLng(-1.45002, -48.4595));
    final matcher = course.matcher('ensaio');
    expect(
      matcher.match(
        TelemetryPoint(
          latitude: -1.45024,
          longitude: -48.4595,
          accuracy: 3,
          timestamp: now,
        ),
        now,
      ),
      isNull,
    );
    expect(matcher.match(saved.forSimulation(now), now), isNotNull);
    expect(saved.toMap()['associacao'], 'pendente');
    final outside = CitizenPickupPoint(const LatLng(-1.45024, -48.4595));
    expect(matcher.match(outside.forSimulation(now), now), isNull);
  });
  test('ponto salvo preserva bairro e não aprova uma rota', () {
    final point = CitizenPickupPoint.fromMap({
      'versao': 1,
      'latitude': -1.453208,
      'longitude': -48.460396,
    })!;
    final address = {
      'cidade': 'Belém',
      'uf': 'PA',
      'bairro': 'Canudos',
      'cep': '66000000',
      'pontoColeta': point.toMap(),
    };
    expect(registeredNeighborhood({'endereco': address}), 'Canudos');
    expect(point.toMap()['associacao'], 'pendente');
    expect(CitizenPickupPoint.fromMap(point.toMap())!.position, point.position);
  });
  test('dados inválidos não viram coordenadas truncadas pelo mapa', () {
    for (final raw in [
      null,
      {},
      {'versao': 2, 'latitude': 0, 'longitude': 0},
      {'versao': 1, 'latitude': double.nan, 'longitude': 0},
      {'versao': 1, 'latitude': 100, 'longitude': 0},
      {'versao': 1, 'latitude': 0, 'longitude': -200},
    ]) {
      expect(CitizenPickupPoint.fromMap(raw), isNull);
    }
  });
  test(
    'limite aceita áreas municipais e exclui buracos e município vizinho',
    () {
      final boundary = BelemBoundary.fromGeoJson(
        jsonEncode({
          'type': 'FeatureCollection',
          'features': [
            {
              'properties': {'codarea': '1501402'},
              'geometry': {
                'type': 'Polygon',
                'coordinates': [
                  [
                    [-49, -2],
                    [-48, -2],
                    [-48, -1],
                    [-49, -1],
                    [-49, -2],
                  ],
                  [
                    [-48.7, -1.7],
                    [-48.6, -1.7],
                    [-48.6, -1.6],
                    [-48.7, -1.6],
                    [-48.7, -1.7],
                  ],
                ],
              },
            },
          ],
        }),
      );
      expect(boundary.contains(const LatLng(-1.45, -48.46)), isTrue);
      expect(boundary.contains(const LatLng(-1.65, -48.65)), isFalse);
      expect(boundary.contains(const LatLng(-1.45, -47.46)), isFalse);
    },
  );
}
