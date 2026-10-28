import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../tracking/domain/models/telemetry_point.dart';
import 'collection_approach.dart';

class ReferenceStreet {
  ReferenceStreet({required this.id, required List<LatLng> geometry})
    : geometry = List.unmodifiable(geometry);
  final String id;
  final List<LatLng> geometry;
}

/// A associação depende de catálogo de vias completo/revisado e cobertura.
/// Catálogo da simulação não constitui aprovação de uso operacional.
class CollectionStreetMatcher {
  CollectionStreetMatcher({
    required List<CollectionStreetPass> passes,
    required List<ReferenceStreet> referenceStreets,
    required this.coverage,
  }) : passes = List.unmodifiable(passes),
       referenceStreets = List.unmodifiable(referenceStreets);
  final List<CollectionStreetPass> passes;
  final List<ReferenceStreet> referenceStreets;
  final LatLngBounds coverage;
  MatchedCollectionPosition? match(
    TelemetryPoint point,
    DateTime now, {
    String? activePassId,
  }) {
    final age = now.difference(point.timestamp);
    if (!point.latitude.isFinite ||
        point.latitude.abs() > 90 ||
        !point.longitude.isFinite ||
        point.longitude.abs() > 180 ||
        !point.accuracy.isFinite ||
        point.accuracy <= 0 ||
        point.accuracy > CollectionApproachEvaluator.maxAccuracy ||
        age.isNegative ||
        age > CollectionApproachEvaluator.freshness) {
      return null;
    }
    final location = LatLng(point.latitude, point.longitude);
    if (!coverage.contains(location) || referenceStreets.isEmpty) {
      return null;
    }
    final candidates = <String>{};
    for (final street in referenceStreets) {
      if (street.id.isEmpty || street.geometry.length < 2) {
        continue;
      }
      final projection = CollectionApproachEvaluator.projectPosition(
        location,
        street.geometry,
      );
      // Inclui qualquer outra rua que a incerteza permita; não escolhe a mais perto.
      if (projection.offset <=
          CollectionApproachEvaluator.corridor + point.accuracy) {
        candidates.add(street.id);
      }
    }
    if (candidates.length != 1) {
      return null;
    }
    final matches = <CollectionStreetPass>[];
    for (final pass in passes) {
      if (!pass.collecting ||
          pass.geometry.length < 2 ||
          pass.streetId != candidates.single ||
          (activePassId != null && pass.id != activePassId)) {
        continue;
      }
      final projection = CollectionApproachEvaluator.projectPosition(
        location,
        pass.geometry,
      );
      if (!projection.ambiguous &&
          projection.offset + point.accuracy <=
              CollectionApproachEvaluator.corridor) {
        matches.add(pass);
      }
    }
    if (matches.length != 1) {
      return null;
    }
    final pass = matches.single;
    return MatchedCollectionPosition(
      position: location,
      accuracy: point.accuracy,
      observedAt: point.timestamp,
      passId: pass.id,
      streetId: pass.streetId,
      revision: pass.revision,
      confirmed: true,
    );
  }
}

/// Adaptador do mesmo TelemetryPoint usado pelo GPS do motorista.
class CollectionGpsAdapter {
  const CollectionGpsAdapter(this.matcher);
  final CollectionStreetMatcher matcher;
  CitizenTruckSample? sample(
    TelemetryPoint point, {
    required DateTime now,
    required String sessionId,
    required String activePassId,
  }) {
    if (sessionId.isEmpty || activePassId.isEmpty) {
      return null;
    }
    final location = matcher.match(point, now, activePassId: activePassId);
    return location == null
        ? null
        : CitizenTruckSample(
            location: location,
            sessionId: sessionId,
            collecting: true,
          );
  }
}
