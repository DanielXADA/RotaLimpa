import 'package:flutter_test/flutter_test.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:coleta_gps/models/map_test_course.dart';
import 'package:coleta_gps/models/citizen_pickup_point.dart';
import 'package:coleta_gps/features/citizen/data/public_collection_sample.dart';
import 'package:coleta_gps/features/citizen/domain/citizen_approach_session.dart';
import 'package:coleta_gps/features/citizen/domain/collection_journey.dart';

void main() {
  test('relógio atrasado aguarda a amostra sem perder os avisos', () {
    final now = DateTime.utc(2026, 10, 8);
    final point = PublicCollectionSample.fromMap({
      'municipioId': 1501402,
      'sessaoId': 'ensaio',
      'passagemId': 'teste',
      'ruaId': 'percurso-teste',
      'revisao': 'fixture',
      'latitude': -1.45,
      'longitude': -48.46,
      'precisao': 3,
      'observadoEm': Timestamp.fromDate(now.add(Duration(milliseconds: 500))),
      'atualizadoEm': Timestamp.fromDate(now.add(Duration(milliseconds: 500))),
      'status': 'coletando',
      'publicado': true,
    });
    expect(point.availableAt(now), false);
    expect(point.availableAt(now.add(Duration(seconds: 1))), true);
    expect(point.availableAt(now.add(Duration(seconds: 32))), false);
  });
  test('percurso com várias curvas entrega avisos no ponto salvo', () {
    final points = <LatLng>[
      LatLng(-1.454496, -48.460903),
      LatLng(-1.454013, -48.46095),
      LatLng(-1.453531, -48.460997),
      LatLng(-1.453436, -48.460323),
      LatLng(-1.453399, -48.460018),
      LatLng(-1.45338, -48.459846),
      LatLng(-1.453375, -48.459794),
      LatLng(-1.453319, -48.4592135),
      LatLng(-1.453263, -48.458633),
      LatLng(-1.452695, -48.458694),
      LatLng(-1.452259, -48.458733),
      LatLng(-1.451894, -48.458775),
      LatLng(-1.451782, -48.458787),
      LatLng(-1.451793, -48.458904),
      LatLng(-1.451847, -48.4594515),
      LatLng(-1.451901, -48.459999),
      LatLng(-1.451113, -48.460088),
    ];
    final course = MapTestCourse(
      name: 'Ensaio com curvas',
      points: points,
      neighbors: [],
      reviewed: true,
    );
    final pickup = CitizenPickupPoint(
      LatLng(-1.4534622326578788, -48.46034299582243),
    );
    final session = CitizenApproachSession();
    final journey = CollectionJourney();
    final events = <CollectionJourneyStage>[];
    for (var distance = 0.0; distance < course.length; distance += 30) {
      final now = DateTime.utc(
        2026,
        10,
        8,
      ).add(Duration(seconds: (distance / 30).round() * 4));
      final citizen = course
          .matcher('fixture')
          .match(pickup.forSimulation(now), now);
      expect(citizen, isNotNull);
      final point = course.positionAt(distance);
      session.accept(
        PublicCollectionSample.fromMap({
          'municipioId': 1501402,
          'sessaoId': 'ensaio',
          'passagemId': 'teste',
          'ruaId': 'percurso-teste',
          'revisao': 'fixture',
          'latitude': point.latitude,
          'longitude': point.longitude,
          'precisao': 3,
          'observadoEm': Timestamp.fromDate(now),
          'atualizadoEm': Timestamp.fromDate(now),
          'status': 'coletando',
          'publicado': true,
        }),
        now,
      );
      final result = session.evaluate(
        pass: course.pass('fixture'),
        citizen: citizen!,
        now: now,
      );
      final event = journey.update(result, key: 'ensaio', observedAt: now);
      if (event != null) events.add(event);
    }
    expect(events, contains(CollectionJourneyStage.approaching));
    expect(events, contains(CollectionJourneyStage.imminent));
    expect(events, contains(CollectionJourneyStage.passed));
  });
}
