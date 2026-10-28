import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:coleta_gps/features/citizen/data/approved_collection_publisher.dart';
import 'package:coleta_gps/features/citizen/data/public_collection_sample.dart';
import 'package:coleta_gps/features/citizen/domain/citizen_approach_session.dart';
import 'package:coleta_gps/features/citizen/domain/collection_approach.dart';
import 'package:coleta_gps/features/citizen/domain/collection_journey.dart';
import 'package:coleta_gps/features/citizen/domain/collection_street_matcher.dart';
import 'package:coleta_gps/features/citizen/domain/ordered_collection_progress.dart';
import 'package:coleta_gps/features/tracking/domain/models/telemetry_point.dart';

/// Synthetic public-contract journey. Never initializes Firebase or reads GPS.
class AlertValidationFixture {
  AlertValidationFixture() {
    matcher = CollectionStreetMatcher(
      passes: [pass],
      referenceStreets: [
        ReferenceStreet(id: 'test-street', geometry: geometry),
      ],
      coverage: LatLngBounds(
        southwest: const LatLng(-1.46, -48.51),
        northeast: const LatLng(-1.44, -48.48),
      ),
    );
  }
  static const geometry = [LatLng(-1.45, -48.5), LatLng(-1.45, -48.49)];
  static const pickup = LatLng(-1.45, -48.497);
  static const positions = [-48.4999, -48.4996, -48.4976, -48.4966, -48.4963];
  final pass = CollectionStreetPass(
    id: 'test-pass',
    streetId: 'test-street',
    revision: 'test-v1',
    geometry: geometry,
    collecting: true,
  );
  late final CollectionStreetMatcher matcher;
  final progress = OrderedCollectionProgress();
  final session = CitizenApproachSession();
  final journey = CollectionJourney();
  final emitted = <CollectionJourneyStage>[];
  int cursor = -1;
  LatLng? truck;
  bool get finished => cursor >= positions.length;
  bool get mapAvailable =>
      journey.stage == CollectionJourneyStage.approaching ||
      journey.stage == CollectionJourneyStage.imminent;
  CollectionJourneyStage? step(DateTime now) {
    if (finished) return null;
    CollectionApproach result;
    if (cursor == -1) {
      cursor = 0;
      result = const CollectionApproach(ApproachStatus.tooFar);
    } else {
      truck = LatLng(-1.45, positions[cursor]);
      cursor++;
      final match = progress.accept(
        matcher,
        TelemetryPoint(
          latitude: truck!.latitude,
          longitude: truck!.longitude,
          accuracy: 3,
          timestamp: now,
        ),
        now,
        'local-alert-validation',
      );
      if (match == null) throw StateError('Amostra sintética rejeitada.');
      final payload = ApprovedCollectionPublisher.payload(
        CitizenTruckSample(
          location: match,
          sessionId: 'local-alert-validation',
          collecting: true,
        ),
        CollectionPublicationStatus.collecting,
        now,
      );
      session.accept(
        PublicCollectionSample.fromMap({
          ...payload,
          'atualizadoEm': Timestamp.fromDate(now),
        }),
        now,
      );
      result = session.evaluate(
        pass: pass,
        citizen: MatchedCollectionPosition(
          position: pickup,
          accuracy: 3,
          observedAt: now,
          passId: pass.id,
          streetId: pass.streetId,
          revision: pass.revision,
          confirmed: true,
        ),
        now: now,
      );
    }
    final stage = journey.update(
      result,
      key: 'local-validation:test-pass',
      observedAt: now,
    );
    if (stage != null) emitted.add(stage);
    return stage;
  }
}
