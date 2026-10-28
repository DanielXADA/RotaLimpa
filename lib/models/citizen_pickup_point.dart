import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../features/tracking/domain/models/telemetry_point.dart';

/// Ponto indicado pelo morador; não constitui associação aprovada a uma rota.
class CitizenPickupPoint {
  const CitizenPickupPoint(this.position);
  final LatLng position;

  static CitizenPickupPoint? fromMap(dynamic value) {
    if (value is! Map ||
        value['versao'] != 1 ||
        value['latitude'] is! num ||
        value['longitude'] is! num) {
      return null;
    }
    final lat = (value['latitude'] as num).toDouble();
    final lon = (value['longitude'] as num).toDouble();
    if (!lat.isFinite || !lon.isFinite || lat.abs() > 90 || lon.abs() > 180) {
      return null;
    }
    return CitizenPickupPoint(LatLng(lat, lon));
  }

  /// Somente ensaio: margem conservadora de 15 m para o ponto manual.
  /// Não representa leitura GPS nem aprovação operacional da associação.
  TelemetryPoint forSimulation(DateTime now) => TelemetryPoint(
    latitude: position.latitude,
    longitude: position.longitude,
    accuracy: 15,
    timestamp: now,
  );

  Map<String, dynamic> toMap() => {
    'versao': 1,
    'latitude': position.latitude,
    'longitude': position.longitude,
    'origem': 'confirmado_pelo_morador',
    'associacao': 'pendente',
  };
}
