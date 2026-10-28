import 'dart:math' as math;
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

enum RouteDirection { straight, left, right, end, unavailable }

/// Prévia geométrica do percurso. Não determina conversões permitidas.
class RouteGuidance {
  const RouteGuidance(this.direction, this.distance, this.remaining);
  final RouteDirection direction;
  final double distance, remaining;
  static const unavailable = RouteGuidance(RouteDirection.unavailable, 0, 0);
  static double distanceBetween(LatLng a, LatLng b) =>
      Geolocator.distanceBetween(
        a.latitude,
        a.longitude,
        b.latitude,
        b.longitude,
      );
  static double bearing(LatLng a, LatLng b) =>
      (Geolocator.bearingBetween(
            a.latitude,
            a.longitude,
            b.latitude,
            b.longitude,
          ) +
          360) %
      360;

  static RouteGuidance calculate(
    List<LatLng> points,
    LatLng? position, {
    bool deviated = false,
  }) {
    if (position == null || points.length < 2 || deviated) return unavailable;
    final lengths = <double>[0];
    for (var i = 1; i < points.length; i++) {
      lengths.add(lengths.last + distanceBetween(points[i - 1], points[i]));
    }
    final projections = <({double offset, double along})>[];
    final scale = math.cos(position.latitude * math.pi / 180);
    for (var i = 0; i < points.length - 1; i++) {
      final a = points[i], b = points[i + 1];
      final x = (b.longitude - a.longitude) * scale,
          y = b.latitude - a.latitude;
      final denominator = x * x + y * y;
      if (denominator == 0) continue;
      final t =
          (((position.longitude - a.longitude) * scale * x +
                      (position.latitude - a.latitude) * y) /
                  denominator)
              .clamp(0.0, 1.0);
      final projected = LatLng(
        a.latitude + t * y,
        a.longitude + t * (b.longitude - a.longitude),
      );
      projections.add((
        offset: distanceBetween(position, projected),
        along: lengths[i] + t * (lengths[i + 1] - lengths[i]),
      ));
    }
    if (projections.isEmpty) return unavailable;
    projections.sort((a, b) => a.offset.compareTo(b.offset));
    final best = projections.first;
    if (best.offset > 30 ||
        projections.any(
          (candidate) =>
              candidate.offset <= best.offset + 5 &&
              (candidate.along - best.along).abs() > 50,
        )) {
      return unavailable;
    }
    final remaining = math.max(0.0, lengths.last - best.along);
    if (remaining <= 15) {
      return RouteGuidance(RouteDirection.end, remaining, remaining);
    }
    // Amostras separadas por pelo menos 20 m evitam instruções por ruído da polilinha.
    for (var i = 1; i < points.length - 1; i++) {
      if (lengths[i] < best.along - 5) continue;
      var before = i - 1, after = i + 1;
      while (before > 0 && lengths[i] - lengths[before] < 20) {
        before--;
      }
      while (after < points.length - 1 && lengths[after] - lengths[i] < 20) {
        after++;
      }
      if (lengths[i] - lengths[before] < 15 ||
          lengths[after] - lengths[i] < 15) {
        continue;
      }
      final delta =
          (bearing(points[i], points[after]) -
                  bearing(points[before], points[i]) +
                  540) %
              360 -
          180;
      if (delta.abs() >= 40 && delta.abs() <= 140) {
        return RouteGuidance(
          delta > 0 ? RouteDirection.right : RouteDirection.left,
          math.max(0.0, lengths[i] - best.along),
          remaining,
        );
      }
    }
    return RouteGuidance(RouteDirection.straight, remaining, remaining);
  }

  static String meters(double value) => value >= 1000
      ? '${(value / 1000).toStringAsFixed(1)} km'
      : '${(value / 10).round() * 10} m';
}
