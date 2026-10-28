import 'package:flutter_test/flutter_test.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:coleta_gps/models/map_test_course.dart';
import 'package:coleta_gps/models/citizen_pickup_point.dart';
import 'package:coleta_gps/features/tracking/domain/models/telemetry_point.dart';
import 'package:coleta_gps/features/citizen/data/public_collection_sample.dart';
import 'package:coleta_gps/features/citizen/domain/citizen_approach_session.dart';
import 'package:coleta_gps/features/citizen/domain/collection_journey.dart';
import 'package:coleta_gps/features/citizen/domain/collection_approach.dart';

void main() {
  final course = MapTestCourse(
    name: 'Fixture de ensaio',
    reviewed: true,
    points: List.generate(9, (i) => LatLng(-1.45, -48.50 + i * .0009)),
    neighbors: [List.generate(9, (i) => LatLng(-1.45045, -48.50 + i * .0009))],
  );
  final start = DateTime.utc(2026, 10, 8, 15);
  PublicCollectionSample sample(double distance, DateTime time) {
    final point = course.positionAt(distance);
    return PublicCollectionSample.fromMap({
      'municipioId': 1501402,
      'sessaoId': 'ensaio',
      'passagemId': 'teste',
      'ruaId': 'percurso-teste',
      'revisao': 'fixture',
      'latitude': point.latitude,
      'longitude': point.longitude,
      'precisao': 3,
      'observadoEm': Timestamp.fromDate(time),
      'atualizadoEm': Timestamp.fromDate(time),
      'status': 'coletando',
      'publicado': true,
    });
  }

  test(
    'Ponto salvo, associação de rua, feed e etapas completam o ensaio em ordem',
    () {
      final session = CitizenApproachSession();
      final journey = CollectionJourney();
      final events = <CollectionJourneyStage>[];
      final resident = course.positionAt(600);
      var i = 0;
      for (var distance = 0.0; distance < course.length; distance += 30) {
        final now = start.add(Duration(seconds: i++ * 4));
        final citizen = course
            .matcher('fixture')
            .match(CitizenPickupPoint(resident).forSimulation(now), now);
        expect(citizen, isNotNull);
        session.accept(sample(distance, now), now);
        final result = session.evaluate(
          pass: course.pass('fixture'),
          citizen: citizen!,
          now: now,
        );
        final event = journey.update(
          result,
          key: 'ensaio/fixture',
          observedAt: now,
        );
        if (event != null) events.add(event);
        if (journey.stage == CollectionJourneyStage.passed) {
          expect(result.eligible, isFalse);
        }
      }
      expect(events, [
        CollectionJourneyStage.started,
        CollectionJourneyStage.approaching,
        CollectionJourneyStage.imminent,
        CollectionJourneyStage.passed,
      ]);
    },
  );
  test('Rua paralela é recusada e feed vencido não libera acompanhamento', () {
    final session = CitizenApproachSession();
    final neighbor = LatLng(-1.45045, course.positionAt(600).longitude);
    expect(
      course
          .matcher('fixture')
          .match(
            TelemetryPoint(
              latitude: neighbor.latitude,
              longitude: neighbor.longitude,
              accuracy: 3,
              timestamp: start,
            ),
            start,
          ),
      isNull,
    );
    session.accept(sample(400, start), start);
    session.accept(
      sample(430, start.add(const Duration(seconds: 4))),
      start.add(const Duration(seconds: 4)),
    );
    final now = start.add(const Duration(seconds: 36));
    final resident = course.positionAt(600);
    final citizen = course
        .matcher('fixture')
        .match(
          TelemetryPoint(
            latitude: resident.latitude,
            longitude: resident.longitude,
            accuracy: 3,
            timestamp: now,
          ),
          now,
        )!;
    expect(
      session
          .evaluate(pass: course.pass('fixture'), citizen: citizen, now: now)
          .status,
      ApproachStatus.unavailable,
    );
  });
}
