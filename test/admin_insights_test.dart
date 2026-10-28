import 'package:coleta_gps/models/admin_insights.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.utc(2026, 10, 7, 15);
  AdminRecord truck({
    DateTime? updated,
    String status = 'em_rota',
    double latitude = -1.45,
  }) => AdminRecord('Caminhão 05', {
    'veiculoId': 'Caminhão 05',
    'status': status,
    'ultimaAtualizacao': (updated ?? now).toIso8601String(),
    'latitude': latitude,
    'longitude': -48.49,
  });
  AdminInsights summary({
    List<AdminRecord> scales = const [],
    List<AdminRecord> vehicles = const [],
    List<AdminRecord> tracking = const [],
  }) => AdminInsights(
    vehicles: vehicles,
    scales: scales,
    tracking: tracking,
    now: now,
  );
  test('mapa remove GPS antigo, futuro, inválido e operação concluída', () {
    final s = summary();
    expect(s.position(truck()), isNotNull);
    expect(
      s.position(truck(updated: now.subtract(const Duration(seconds: 60)))),
      isNotNull,
    );
    expect(
      s.position(truck(updated: now.subtract(const Duration(seconds: 61)))),
      isNull,
    );
    expect(
      s.position(truck(updated: now.add(const Duration(seconds: 1)))),
      isNull,
    );
    expect(s.position(truck(latitude: double.nan)), isNull);
    expect(s.position(truck(latitude: 91)), isNull);
    expect(s.position(truck(status: 'concluido')), isNull);
  });
  test('conflito de motorista e veículo ignora rascunhos e cancelamentos', () {
    final active = [
      for (final id in ['a', 'b'])
        AdminRecord(id, {
          'status': 'Ativa',
          'veiculoId': 'cam05',
          'motoristaUid': 'uid1',
          'motorista': 'São Brás',
        }),
    ];
    final vehicles = [
      const AdminRecord('cam05', {
        'ativo': true,
        'nome': 'Caminhão 05',
        'escalaAtualId': 'a',
      }),
    ];
    final s = summary(
      scales: [
        ...active,
        const AdminRecord('c', {
          'status': 'Rascunho',
          'veiculoId': 'cam05',
          'motoristaUid': 'uid1',
        }),
        const AdminRecord('d', {
          'status': 'Cancelada',
          'veiculoId': 'cam05',
          'motoristaUid': 'uid1',
        }),
      ],
      vehicles: vehicles,
    );
    expect(s.activeScales.length, 2);
    expect(
      s.attention.where((a) => a.title.contains('Mais de uma escala')).length,
      1,
    );
    expect(
      s.attention.where((a) => a.title.contains('Motorista com')).length,
      1,
    );
    expect(s.attention.where((a) => a.title.contains('Atribuição')).length, 1);
  });
  test('veículo inativo ou ausente impede indicador de atribuição regular', () {
    final scale = const AdminRecord('a', {
      'status': 'Ativa',
      'veiculoId': 'cam05',
      'motoristaUid': 'uid1',
    });
    expect(
      summary(scales: [scale]).attention.single.title,
      contains('indisponível'),
    );
    expect(
      summary(
        scales: [scale],
        vehicles: [
          const AdminRecord('cam05', {'ativo': false}),
        ],
      ).attention.single.urgent,
      isTrue,
    );
  });
  test('desvio fresco e GPS desatualizado geram alertas distintos', () {
    expect(
      summary(tracking: [truck(status: 'desvio')]).attention.single.title,
      contains('Desvio'),
    );
    expect(
      summary(
        tracking: [
          truck(
            status: 'desvio',
            updated: now.subtract(const Duration(minutes: 2)),
          ),
        ],
      ).attention.single.title,
      contains('desatualizada'),
    );
    expect(summary(tracking: [truck(status: 'concluido')]).attention, isEmpty);
  });
}
