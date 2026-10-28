import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:coleta_gps/services/road_course_service.dart';
import 'package:coleta_gps/models/map_test_course.dart';

String geometry(Object points) => jsonEncode({
  'code': 'Ok',
  'routes': [
    {
      'geometry': {'type': 'LineString', 'coordinates': points},
    },
  ],
});
void main() {
  test('Trechos identificados cobrem o percurso em ordem', () async {
    final service = RoadCourseService(
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'code': 'Ok',
            'routes': [
              {
                'geometry': {
                  'type': 'LineString',
                  'coordinates': [
                    [-48.49, -1.45],
                    [-48.4895, -1.45],
                    [-48.489, -1.45],
                  ],
                },
                'legs': [
                  {
                    'steps': [
                      {
                        'name': 'Rua A',
                        'geometry': {
                          'coordinates': [
                            [-48.49, -1.45],
                            [-48.4895, -1.45],
                          ],
                        },
                      },
                      {
                        'name': 'Rua B',
                        'geometry': {
                          'coordinates': [
                            [-48.4895, -1.45],
                            [-48.489, -1.45],
                          ],
                        },
                      },
                    ],
                  },
                ],
              },
            ],
          }),
          200,
        ),
      ),
    );
    addTearDown(service.close);
    final points = await service.calculate([
      const LatLng(-1.45, -48.49),
      const LatLng(-1.45, -48.489),
    ]);
    expect(service.suggestedSections.map((s) => s['nome']), ['Rua A', 'Rua B']);
    expect(service.suggestedSections.first['inicio'], 0);
    expect(
      service.suggestedSections.first['fim'],
      service.suggestedSections.last['inicio'],
    );
    expect(service.suggestedSections.last['fim'], points.length - 1);
  });

  test(
    'Sugestões preservam retorno à mesma rua e não aprovam catálogo',
    () async {
      final service = RoadCourseService(
        client: MockClient((request) async {
          expect(request.url.queryParameters['steps'], 'true');
          return http.Response(
            jsonEncode({
              'code': 'Ok',
              'routes': [
                {
                  'geometry': {
                    'type': 'LineString',
                    'coordinates': [
                      [-48.49, -1.45],
                      [-48.489, -1.45],
                    ],
                  },
                  'legs': [
                    {
                      'steps': [
                        {'name': 'Rua A'},
                        {'name': 'Rua A'},
                        {'name': ''},
                        {'name': 'Rua B'},
                        {'name': 'Rua A'},
                      ],
                    },
                  ],
                },
              ],
            }),
            200,
          );
        }),
      );
      addTearDown(service.close);
      final points = await service.calculate([
        const LatLng(-1.45, -48.49),
        const LatLng(-1.45, -48.489),
      ]);
      expect(service.suggestedStreetNames, ['Rua A', 'Rua B', 'Rua A']);
      final course = MapTestCourse(
        name: 'Rascunho',
        points: points,
        neighbors: [],
        reviewed: false,
        suggestedStreetNames: service.suggestedStreetNames,
      );
      final restored = MapTestCourse.fromMap(course.toMap());
      expect(restored.suggestedStreetNames, service.suggestedStreetNames);
      expect(restored.reviewed, isFalse);
      expect(course.toMap()['liberadoOperacao'], isFalse);
    },
  );

  test(
    'Consulta mantém ordem e envia somente os pontos e opções de geometria',
    () async {
      final service = RoadCourseService(
        client: MockClient((request) async {
          expect(request.url.host, 'router.project-osrm.org');
          expect(request.url.path, contains('-48.49,-1.45;-48.489,-1.45'));
          expect(request.url.queryParameters.keys.toSet(), {
            'overview',
            'geometries',
            'steps',
          });
          return http.Response(
            geometry([
              [-48.49, -1.45],
              [-48.489, -1.45],
            ]),
            200,
          );
        }),
      );
      addTearDown(service.close);
      expect(
        await service.calculate([
          const LatLng(-1.45, -48.49),
          const LatLng(-1.45, -48.489),
        ]),
        isNotEmpty,
      );
    },
  );
  test(
    'Preserva curva e subdivide segmentos longos sem trocar latitude/longitude',
    () {
      final points = RoadCourseService.decode(
        geometry([
          [-48.49, -1.45],
          [-48.488, -1.45],
          [-48.488, -1.449],
        ]),
      );
      expect(points.first, const LatLng(-1.45, -48.49));
      expect(points.last, const LatLng(-1.449, -48.488));
      for (var i = 1; i < points.length; i++) {
        expect(
          MapTestCourse.meters(points[i - 1], points[i]),
          lessThanOrEqualTo(100.01),
        );
      }
    },
  );
  test(
    'Rejeita resposta ausente, coordenadas fora da faixa e excesso de extensão',
    () {
      for (final body in [
        '{}',
        geometry([
          [181, -1],
          [-48, -1],
        ]),
        geometry([
          [-48, -1],
          [-47, -1],
        ]),
      ]) {
        expect(() => RoadCourseService.decode(body), throwsFormatException);
      }
    },
  );
}
