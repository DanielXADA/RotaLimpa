import 'dart:math' as math;
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Uma ocorrência dirigida de uma rua no percurso. Repetições têm IDs distintos.
/// A identidade da rua deve vir de associação confiável, nunca só de um raio.
enum CollectionSide { both, left, right }

class CollectionStreetPass {
  CollectionStreetPass({
    required this.id,
    required this.streetId,
    required this.revision,
    required List<LatLng> geometry,
    required this.collecting,
    this.collectionSide = CollectionSide.both,
  }) : geometry = List.unmodifiable(geometry);
  final String id, streetId, revision;
  final List<LatLng> geometry;
  final bool collecting;
  final CollectionSide collectionSide;

  bool serves(LatLng point) {
    if (collectionSide == CollectionSide.both) return true;
    final projection = CollectionApproachEvaluator.projectPosition(
      point,
      geometry,
    );
    // O ponto fixo precisa estar claramente de um lado da geometria dirigida.
    if (projection.ambiguous || projection.signedOffset.abs() < 2) return false;
    return collectionSide == CollectionSide.left
        ? projection.signedOffset > 0
        : projection.signedOffset < 0;
  }
}

class MatchedCollectionPosition {
  const MatchedCollectionPosition({
    required this.position,
    required this.accuracy,
    required this.observedAt,
    required this.passId,
    required this.streetId,
    required this.revision,
    required this.confirmed,
  });
  final LatLng position;
  final double accuracy;
  final DateTime observedAt;
  final String passId, streetId, revision;
  final bool confirmed;
}

class CitizenTruckSample {
  const CitizenTruckSample({
    required this.location,
    required this.sessionId,
    required this.collecting,
  });
  final MatchedCollectionPosition location;
  final String sessionId;
  final bool collecting;
}

enum ApproachStatus {
  approaching,
  unavailable,
  wrongStreet,
  uncertainLocation,
  staleLocation,
  ambiguousGeometry,
  notAdvancing,
  alreadyPassed,
  tooFar,
}

class CollectionApproach {
  const CollectionApproach(this.status, [this.distanceAlongStreet]);
  final ApproachStatus status;
  final double? distanceAlongStreet;
  bool get eligible => status == ApproachStatus.approaching;
}

/// Regra conservadora para aviso em primeiro plano, ainda sem fonte pública.
/// Não estima horário, não dispara notificações e não consulta dados privados.
class CollectionApproachEvaluator {
  const CollectionApproachEvaluator();
  static const double alertDistance = 300;
  static const double maxAccuracy = 15;
  static const double corridor = 20;
  static const Duration freshness = Duration(seconds: 30);

  CollectionApproach evaluate({
    required CollectionStreetPass pass,
    required MatchedCollectionPosition citizen,
    required CitizenTruckSample current,
    required CitizenTruckSample? previous,
    required DateTime now,
  }) {
    const unavailable = CollectionApproach(ApproachStatus.unavailable);
    if (!pass.collecting ||
        !current.collecting ||
        previous == null ||
        !previous.collecting ||
        current.sessionId.isEmpty ||
        current.sessionId != previous.sessionId ||
        pass.id.isEmpty ||
        pass.streetId.isEmpty ||
        pass.revision.isEmpty ||
        pass.geometry.length < 2 ||
        !pass.geometry.every(_valid)) {
      return unavailable;
    }
    if (!pass.serves(citizen.position)) {
      return const CollectionApproach(ApproachStatus.wrongStreet);
    }
    final locations = [citizen, current.location, previous.location];
    for (final location in locations) {
      if (!location.confirmed ||
          location.passId != pass.id ||
          location.streetId != pass.streetId ||
          location.revision != pass.revision) {
        return const CollectionApproach(ApproachStatus.wrongStreet);
      }
      final age = now.difference(location.observedAt);
      if (age.isNegative || age > freshness) {
        return const CollectionApproach(ApproachStatus.staleLocation);
      }
      if (!_valid(location.position) ||
          !location.accuracy.isFinite ||
          location.accuracy <= 0 ||
          location.accuracy > maxAccuracy) {
        return const CollectionApproach(ApproachStatus.uncertainLocation);
      }
    }
    if (!current.location.observedAt.isAfter(previous.location.observedAt) ||
        current.location.observedAt.difference(previous.location.observedAt) >
            const Duration(seconds: 20)) {
      return const CollectionApproach(ApproachStatus.staleLocation);
    }
    final projections = locations
        .map((p) => projectPosition(p.position, pass.geometry))
        .toList();
    for (var i = 0; i < projections.length; i++) {
      if (projections[i].ambiguous) {
        return const CollectionApproach(ApproachStatus.ambiguousGeometry);
      }
      // A faixa de incerteza inteira deve caber no corredor do trecho.
      if (projections[i].offset + locations[i].accuracy > corridor) {
        return const CollectionApproach(ApproachStatus.uncertainLocation);
      }
    }
    final remaining = projections[0].along - projections[1].along;
    if (remaining <= 0) {
      return CollectionApproach(ApproachStatus.alreadyPassed, remaining);
    }
    if (projections[1].along - projections[2].along <=
        current.location.accuracy + previous.location.accuracy) {
      return const CollectionApproach(ApproachStatus.notAdvancing);
    }
    if (remaining > alertDistance) {
      return CollectionApproach(ApproachStatus.tooFar, remaining);
    }
    return CollectionApproach(ApproachStatus.approaching, remaining);
  }

  static bool _valid(LatLng p) =>
      p.latitude.isFinite &&
      p.longitude.isFinite &&
      p.latitude.abs() <= 90 &&
      p.longitude.abs() <= 180;

  // Projeção métrica local, destinada a trechos curtos de rua em Belém.
  // Não usar uma geometria do município inteiro como um único trecho.
  static StreetProjection projectPosition(LatLng point, List<LatLng> geometry) {
    const radius = 6371000.0;
    const radians = math.pi / 180;
    final scaleX = radius * radians * math.cos(point.latitude * radians);
    const scaleY = radius * radians;
    final candidates = <StreetProjection>[];
    var accumulated = 0.0;
    for (var i = 0; i < geometry.length - 1; i++) {
      final a = geometry[i], b = geometry[i + 1];
      final ax = (a.longitude - point.longitude) * scaleX;
      final ay = (a.latitude - point.latitude) * scaleY;
      final dx = (b.longitude - a.longitude) * scaleX;
      final dy = (b.latitude - a.latitude) * scaleY;
      final length = math.sqrt(dx * dx + dy * dy);
      if (length == 0) {
        continue;
      }
      final t = (-(ax * dx + ay * dy) / (length * length)).clamp(0.0, 1.0);
      final x = ax + t * dx, y = ay + t * dy;
      candidates.add(
        StreetProjection(
          accumulated + t * length,
          math.sqrt(x * x + y * y),
          false,
          (dx * -ay - dy * -ax) / length,
        ),
      );
      accumulated += length;
    }
    if (candidates.isEmpty) {
      return const StreetProjection(0, double.infinity);
    }
    candidates.sort((a, b) => a.offset.compareTo(b.offset));
    final best = candidates.first;
    final ambiguous = candidates
        .skip(1)
        .any(
          (p) =>
              p.offset <= best.offset + 8 && (p.along - best.along).abs() > 25,
        );
    return StreetProjection(
      best.along,
      best.offset,
      ambiguous,
      best.signedOffset,
    );
  }
}

class StreetProjection {
  const StreetProjection(
    this.along,
    this.offset, [
    this.ambiguous = false,
    this.signedOffset = 0,
  ]);
  final double along, offset, signedOffset;
  final bool ambiguous;
}

/// Supressão de duplicados por sessão, revisão e passagem, em memória.
/// Persistência por conta e sessão será exigida na integração das notificações.
class CollectionAlertGate {
  final Set<(String, String, String)> _delivered = {};
  bool take(
    CollectionApproach result, {
    required String sessionId,
    required CollectionStreetPass pass,
  }) =>
      result.eligible &&
      sessionId.isNotEmpty &&
      pass.id.isNotEmpty &&
      pass.revision.isNotEmpty &&
      _delivered.add((sessionId, pass.revision, pass.id));
  void clear() => _delivered.clear();
}
