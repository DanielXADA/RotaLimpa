import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:coleta_gps/models/map_test_course.dart';
import 'package:coleta_gps/features/tracking/domain/models/telemetry_point.dart';
import 'package:coleta_gps/features/citizen/domain/collection_approach.dart';

void main() {
  const a = LatLng(-1.45, -48.49), b = LatLng(-1.451, -48.49);
  MapTestCourse course({List<List<LatLng>> neighbors = const []}) =>
      MapTestCourse(
        name: 'Teste',
        points: [a, b],
        neighbors: neighbors,
        reviewed: true,
      );
  test(
    'percurso salvo permanece não liberado; interpolação respeita sentido e limites',
    () {
      final c = course();
      expect(c.toMap()['liberadoOperacao'], false);
      expect(c.toMap()['somenteTeste'], true);
      expect(c.positionAt(-10), a);
      expect(c.positionAt(c.length + 100), b);
      expect(MapTestCourse.meters(a, c.positionAt(30)), closeTo(30, .01));
      expect(MapTestCourse.fromMap(c.toMap()).points, [a, b]);
    },
  );
  test(
    'ruas vizinhas usam documentos em vez de arrays aninhados no Firestore',
    () {
      final c = course(
        neighbors: [
          [a, b],
          [b, a],
        ],
      );
      final encoded = c.toMap()['ruasVizinhas'] as List;
      expect(encoded.every((street) => street is Map), isTrue);
      expect((encoded.first as Map)['pontos'], isA<List>());
      expect(MapTestCourse.fromMap(c.toMap()).neighbors, [
        [a, b],
        [b, a],
      ]);
      final legacy = {
        ...c.toMap(),
        'ruasVizinhas': [
          MapTestCourse.encode([a, b]),
        ],
      };
      expect(MapTestCourse.fromMap(legacy).neighbors, [
        [a, b],
      ]);
    },
  );
  test('geometrias inválidas e atalhos não podem ser salvos', () {
    expect(
      () => MapTestCourse(
        name: '',
        points: [a, b],
        neighbors: [],
        reviewed: false,
      ),
      throwsFormatException,
    );
    expect(
      () => MapTestCourse(
        name: 'Teste',
        points: [a, a],
        neighbors: [],
        reviewed: false,
      ),
      throwsFormatException,
    );
    expect(
      () => MapTestCourse(
        name: 'Teste',
        points: [a, const LatLng(-1.46, -48.49)],
        neighbors: [],
        reviewed: false,
      ),
      throwsFormatException,
    );
    expect(
      () => MapTestCourse.decode([
        {'latitude': 91, 'longitude': 0},
      ]),
      throwsFormatException,
    );
  });
  test(
    'catálogo rejeita rua paralela próxima em vez de escolher a mais perto',
    () {
      final now = DateTime.utc(2026, 10, 5);
      final c = course(
        neighbors: [
          [const LatLng(-1.45, -48.4898), const LatLng(-1.451, -48.4898)],
        ],
      );
      final p = TelemetryPoint(
        latitude: -1.4505,
        longitude: -48.49,
        accuracy: 3,
        timestamp: now,
      );
      expect(c.matcher('revision').match(p, now), isNull);
    },
  );
  test(
    'aviso exige avanço pelo percurso e cidadão adiante; pausa e dados antigos bloqueiam',
    () {
      final c = course(), now = DateTime.utc(2026, 10, 5, 12);
      final matcher = c.matcher('revision'), pass = c.pass('revision');
      MatchedCollectionPosition match(double distance, DateTime time) =>
          matcher.match(
            TelemetryPoint(
              latitude: c.positionAt(distance).latitude,
              longitude: c.positionAt(distance).longitude,
              accuracy: 3,
              timestamp: time,
            ),
            time,
          )!;
      final citizen = match(80, now);
      final previous = CitizenTruckSample(
        location: match(0, now.subtract(const Duration(seconds: 4))),
        sessionId: 'test',
        collecting: true,
      );
      final current = CitizenTruckSample(
        location: match(30, now),
        sessionId: 'test',
        collecting: true,
      );
      final evaluator = const CollectionApproachEvaluator();
      expect(
        evaluator
            .evaluate(
              pass: pass,
              citizen: citizen,
              current: current,
              previous: previous,
              now: now,
            )
            .eligible,
        true,
      );
      expect(
        evaluator
            .evaluate(
              pass: pass,
              citizen: citizen,
              current: CitizenTruckSample(
                location: current.location,
                sessionId: 'test',
                collecting: false,
              ),
              previous: previous,
              now: now,
            )
            .eligible,
        false,
      );
      expect(
        evaluator
            .evaluate(
              pass: pass,
              citizen: citizen,
              current: current,
              previous: previous,
              now: now.add(const Duration(seconds: 31)),
            )
            .eligible,
        false,
      );
    },
  );
}
