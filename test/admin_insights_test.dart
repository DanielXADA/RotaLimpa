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
  test('simulação não aparece no mapa real nem gera pendências reais', () {
    final simulated = AdminRecord('simulated', {
      ...truck().data,
      'simulado': true,
    });
    final s = summary(tracking: [simulated]);
    expect(s.position(simulated), isNull);
    expect(s.attention, isEmpty);
    expect(
      operationalFleet(tracking: [simulated], vehicles: [], insights: s),
      isEmpty,
    );
  });
  test(
    'escala reivindicável pode aguardar veículo sem falsa indisponibilidade',
    () {
      final s = summary(
        scales: [
          const AdminRecord('scale', {
            'status': 'Ativa',
            'modoAtribuicao': 'reivindicacao',
            'motoristaUid': 'driver',
          }),
        ],
      );
      expect(s.attention, isEmpty);
    },
  );
  test(
    'lista e mapa combinam busca e situação sem perder GPS desatualizado',
    () {
      final recent = truck(status: 'desvio');
      final stale = AdminRecord('stale', {
        ...truck(updated: now.subtract(const Duration(minutes: 2))).data,
        'veiculoId': 'cam2',
      });
      final all = [recent, stale, truck(status: 'concluido')];
      final s = summary(tracking: all);
      final vehicles = [
        const AdminRecord('cam2', {
          'nome': 'Compactador Sul',
          'placa': 'ABC1234',
        }),
      ];
      expect(
        operationalFleet(tracking: all, vehicles: vehicles, insights: s).length,
        2,
      );
      expect(
        operationalFleet(
          tracking: all,
          vehicles: vehicles,
          insights: s,
          query: 'abc1234',
          filter: 'Sem posição recente',
        ).single.id,
        'stale',
      );
      expect(
        operationalFleet(
          tracking: all,
          vehicles: vehicles,
          insights: s,
          query: 'abc1234',
          filter: 'Posição recente',
        ),
        isEmpty,
      );
      expect(
        operationalFleet(
          tracking: all,
          vehicles: vehicles,
          insights: s,
          filter: 'Desvios',
        ).single,
        recent,
      );
    },
  );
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
