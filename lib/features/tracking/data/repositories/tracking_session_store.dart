import '../../domain/models/telemetry_point.dart';

class TrackingSession {
  final Map<String, dynamic> snapshot;
  final List<TelemetryPoint> points;
  TrackingSession({
    required Map<String, dynamic> snapshot,
    required List<TelemetryPoint> points,
  }) : snapshot = Map.unmodifiable(snapshot),
       points = List.unmodifiable(points);
}

abstract class TrackingSessionStore {
  Future<TrackingSession?> load(String routeId);
  Future<void> save(String routeId, TrackingSession session);
}

abstract class RestartableTrackingSessionStore implements TrackingSessionStore {
  Future<void> prepareNext(String routeId);
}
