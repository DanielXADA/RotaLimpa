import 'package:google_maps_flutter/google_maps_flutter.dart';

class AdminRecord {
  const AdminRecord(this.id, this.data);
  final String id;
  final Map<String, dynamic> data;
  String text(String field, [String fallback = 'Não informado']) {
    final value = data[field];
    return value == null || value.toString().trim().isEmpty
        ? fallback
        : value.toString();
  }
}

class AdminAttention {
  const AdminAttention(
    this.title,
    this.detail,
    this.page, {
    this.urgent = false,
  });
  final String title, detail;
  final int page;
  final bool urgent;
}

/// Uses only current records; simulated trucks are intentionally excluded.
class AdminInsights {
  AdminInsights({
    required this.vehicles,
    required this.scales,
    required this.tracking,
    required this.now,
  });
  final List<AdminRecord> vehicles, scales, tracking;
  final DateTime now;
  bool fresh(AdminRecord record) {
    final raw = record.data['ultimaAtualizacao'];
    final updated = raw is String ? DateTime.tryParse(raw) : null;
    if (updated == null) return false;
    final age = now.difference(updated);
    return age >= Duration.zero && age <= const Duration(seconds: 60);
  }

  LatLng? position(AdminRecord record) {
    final lat = record.data['latitude'], lng = record.data['longitude'];
    if (!fresh(record) ||
        record.data['status'] == 'concluido' ||
        lat is! num ||
        lng is! num ||
        !lat.isFinite ||
        !lng.isFinite ||
        lat.abs() > 90 ||
        lng.abs() > 180) {
      return null;
    }
    return LatLng(lat.toDouble(), lng.toDouble());
  }

  List<AdminRecord> get activeScales =>
      scales.where((s) => s.data['status'] == 'Ativa').toList();
  List<AdminAttention> get attention {
    final items = <AdminAttention>[];
    final byVehicle = <String, List<AdminRecord>>{};
    final byDriver = <String, List<AdminRecord>>{};
    for (final scale in activeScales) {
      final vehicle = scale.text('veiculoId', ''),
          driver = scale.text('motoristaUid', '');
      if (vehicle.isNotEmpty) {
        byVehicle.putIfAbsent(vehicle, () => []).add(scale);
      }
      if (driver.isNotEmpty) byDriver.putIfAbsent(driver, () => []).add(scale);
      final matching = vehicles.where((v) => v.id == vehicle);
      if (matching.isEmpty || matching.first.data['ativo'] != true) {
        items.add(
          AdminAttention(
            'Escala com veículo indisponível',
            scale.text('motorista'),
            1,
            urgent: true,
          ),
        );
      } else if (matching.first.data['escalaAtualId'] != scale.id) {
        items.add(
          AdminAttention(
            'Atribuição do veículo precisa de conferência',
            '${matching.first.text('nome')} • ${scale.text('motorista')}',
            1,
          ),
        );
      }
    }
    for (final group in byVehicle.values.where((g) => g.length > 1)) {
      items.add(
        AdminAttention(
          'Mais de uma escala ativa para o mesmo veículo',
          '${group.length} escalas • ${group.map((s) => s.text('motorista')).join(', ')}',
          1,
          urgent: true,
        ),
      );
    }
    for (final group in byDriver.values.where((g) => g.length > 1)) {
      items.add(
        AdminAttention(
          'Motorista com mais de uma escala ativa',
          '${group.first.text('motorista')} • ${group.length} escalas',
          1,
          urgent: true,
        ),
      );
    }
    for (final truck in tracking.where(
      (t) => t.data['status'] != 'concluido',
    )) {
      if (!fresh(truck)) {
        items.add(
          AdminAttention(
            'Posição do caminhão desatualizada',
            '${truck.text('veiculoId', truck.id)} • última atualização: ${truck.text('ultimaAtualizacao')}',
            0,
          ),
        );
      } else if (truck.data['status'] == 'desvio') {
        items.add(
          AdminAttention(
            'Desvio informado pelo aplicativo do caminhão',
            truck.text('veiculoId', truck.id),
            0,
            urgent: true,
          ),
        );
      } else if (position(truck) == null) {
        items.add(
          AdminAttention(
            'Coordenadas do caminhão inválidas',
            truck.text('veiculoId', truck.id),
            0,
          ),
        );
      }
    }
    return items;
  }
}
