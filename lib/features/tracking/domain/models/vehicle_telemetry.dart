import 'package:equatable/equatable.dart';

/// Modelo de documento para a coleção `veiculos_ativos` no Firestore.
/// Cada caminhão ativo possui exatamente UM documento atualizado periodicamente
/// (5 a 8s), permitindo animação fluida (lerp) na Web e reduzindo drasticamente custos.
class VehicleTelemetry extends Equatable {
  final String veiculoId;
  final String motoristaEmail;
  final String rotaId;
  final double latitude;
  final double longitude;
  final double speed;
  final double heading;
  final String status; // 'em_rota', 'parado', 'desvio', 'concluido'
  final DateTime ultimaAtualizacao;

  const VehicleTelemetry({
    required this.veiculoId,
    required this.motoristaEmail,
    required this.rotaId,
    required this.latitude,
    required this.longitude,
    required this.speed,
    required this.heading,
    required this.status,
    required this.ultimaAtualizacao,
  });

  Map<String, dynamic> toMap() {
    return {
      'veiculoId': veiculoId,
      'motoristaEmail': motoristaEmail,
      'rotaId': rotaId,
      'latitude': latitude,
      'longitude': longitude,
      'speed': speed,
      'heading': heading,
      'status': status,
      'ultimaAtualizacao': ultimaAtualizacao.toIso8601String(),
    };
  }

  factory VehicleTelemetry.fromMap(Map<String, dynamic> map) {
    return VehicleTelemetry(
      veiculoId: map['veiculoId'] as String? ?? '',
      motoristaEmail: map['motoristaEmail'] as String? ?? '',
      rotaId: map['rotaId'] as String? ?? '',
      latitude: (map['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 0.0,
      speed: (map['speed'] as num?)?.toDouble() ?? 0.0,
      heading: (map['heading'] as num?)?.toDouble() ?? 0.0,
      status: map['status'] as String? ?? 'em_rota',
      ultimaAtualizacao: DateTime.tryParse(map['ultimaAtualizacao'] as String? ?? '') ?? DateTime.now(),
    );
  }

  @override
  List<Object?> get props => [
        veiculoId,
        motoristaEmail,
        rotaId,
        latitude,
        longitude,
        speed,
        heading,
        status,
        ultimaAtualizacao,
      ];
}
