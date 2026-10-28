import 'package:flutter_test/flutter_test.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:coleta_gps/features/citizen/domain/collection_approach.dart';
import 'package:coleta_gps/features/citizen/domain/collection_street_matcher.dart';
import 'package:coleta_gps/features/citizen/domain/ordered_collection_progress.dart';
import 'package:coleta_gps/features/citizen/domain/citizen_approach_session.dart';
import 'package:coleta_gps/features/citizen/domain/collection_journey.dart';
import 'package:coleta_gps/features/citizen/data/approved_collection_publisher.dart';
import 'package:coleta_gps/features/citizen/data/public_collection_sample.dart';
import 'package:coleta_gps/features/citizen/data/collection_execution_event.dart';
import 'package:coleta_gps/features/tracking/domain/models/telemetry_point.dart';

void main() {
  final start = DateTime.utc(2026, 10, 24, 15);
  final geometry = [const LatLng(-1.45, -48.5), const LatLng(-1.45, -48.49)];
  final pass = CollectionStreetPass(
    id: 'p1',
    streetId: 'street1',
    revision: 'v1',
    geometry: geometry,
    collecting: true,
  );
  final matcher = CollectionStreetMatcher(
    passes: [pass],
    referenceStreets: [ReferenceStreet(id: 'street1', geometry: geometry)],
    coverage: LatLngBounds(
      southwest: const LatLng(-1.46, -48.51),
      northeast: const LatLng(-1.44, -48.48),
    ),
  );
  final sessionId = 'route_${start.millisecondsSinceEpoch}',
      key = 'route:v1:p1';
  MatchedCollectionPosition citizen(DateTime now) => MatchedCollectionPosition(
    position: const LatLng(-1.45, -48.497),
    accuracy: 3,
    observedAt: now,
    passId: 'p1',
    streetId: 'street1',
    revision: 'v1',
    confirmed: true,
  );
  test(
    'GPS publicado gera início, aproximação, preparação e passagem sem repetir',
    () {
      final progress = OrderedCollectionProgress(),
          session = CitizenApproachSession(),
          journey = CollectionJourney();
      final emitted = <CollectionJourneyStage>[];
      journey.select(key);
      final event = CollectionExecutionEvent(
        sessionId: sessionId,
        revision: 'v1',
        startedAt: start,
        updatedAt: start,
        status: 'coletando',
      );
      expect(event.activeAt(start), true);
      emitted.add(
        journey.update(
          const CollectionApproach(ApproachStatus.tooFar),
          key: key,
          observedAt: start,
        )!,
      );
      const longitudes = [-48.4999, -48.4996, -48.4976, -48.4966, -48.4963];
      for (var i = 0; i < longitudes.length; i++) {
        final now = start.add(Duration(seconds: i * 5));
        final match = progress.accept(
          matcher,
          TelemetryPoint(
            latitude: -1.45,
            longitude: longitudes[i],
            accuracy: 3,
            timestamp: now,
          ),
          now,
          sessionId,
        );
        expect(match, isNotNull);
        final truck = CitizenTruckSample(
          location: match!,
          sessionId: sessionId,
          collecting: true,
        );
        final wire = ApprovedCollectionPublisher.payload(
          truck,
          CollectionPublicationStatus.collecting,
          now,
        );
        // Resolve the server timestamp as Firestore does before notifying readers.
        final received = PublicCollectionSample.fromMap({
          ...wire,
          'atualizadoEm': Timestamp.fromDate(now),
        });
        session.accept(received, now);
        final result = session.evaluate(
          pass: pass,
          citizen: citizen(now),
          now: now,
        );
        final stage = journey.update(result, key: key, observedAt: now);
        if (stage != null) emitted.add(stage);
        expect(journey.update(result, key: key, observedAt: now), isNull);
      }
      expect(emitted, [
        CollectionJourneyStage.started,
        CollectionJourneyStage.approaching,
        CollectionJourneyStage.imminent,
        CollectionJourneyStage.passed,
      ]);
      expect(journey.stage, CollectionJourneyStage.passed);
      expect(
        journey.update(
          const CollectionApproach(ApproachStatus.approaching, 20),
          key: key,
          observedAt: start.add(const Duration(seconds: 25)),
        ),
        isNull,
      );
    },
  );
  test(
    'rua vizinha não entra no canal e encerrar não comprova passagem no ponto',
    () {
      final progress = OrderedCollectionProgress();
      expect(
        progress.accept(
          matcher,
          TelemetryPoint(
            latitude: -1.4504,
            longitude: -48.498,
            accuracy: 3,
            timestamp: start,
          ),
          start,
          sessionId,
        ),
        isNull,
      );
      final journey = CollectionJourney();
      journey.update(
        const CollectionApproach(ApproachStatus.tooFar),
        key: key,
        observedAt: start,
      );
      final finished = CollectionExecutionEvent(
        sessionId: sessionId,
        revision: 'v1',
        startedAt: start,
        updatedAt: start,
        status: 'concluido',
      );
      expect(
        finished.completedAt(start, revision: 'v1', sessionId: sessionId),
        true,
      );
      expect(journey.stage, CollectionJourneyStage.started);
    },
  );
}
