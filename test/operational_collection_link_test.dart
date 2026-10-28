import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:coleta_gps/features/citizen/domain/collection_approach.dart';
import 'package:coleta_gps/features/citizen/domain/pickup_program.dart';
import 'package:coleta_gps/features/citizen/domain/ordered_collection_progress.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:coleta_gps/features/citizen/data/operational_collection_link.dart';
import 'package:coleta_gps/features/tracking/domain/models/telemetry_point.dart';

void main() {
  final now = DateTime.utc(2026, 10, 10, 12);
  final points = [
    {'latitude': -1.45, 'longitude': -48.5},
    {'latitude': -1.45, 'longitude': -48.49},
  ];
  Map<String, dynamic> config() => {
    'rotaId': 'rota1',
    'motoristaUid': 'driver1',
    'publicId': 'rota1',
    'revisao': 'rev1',
    'habilitado': true,
    'catalogoAprovado': true,
    'somenteTeste': false,
    'validoDe': Timestamp.fromDate(now.subtract(const Duration(days: 1))),
    'validoAte': Timestamp.fromDate(now.add(const Duration(days: 10))),
    'diasSemana': [2, 4, 6],
    'cobertura': {
      'sudoeste': {'latitude': -1.46, 'longitude': -48.51},
      'nordeste': {'latitude': -1.44, 'longitude': -48.48},
    },
    'passagens': [
      {'id': 'p1', 'ruaId': 'rua1', 'pontos': points, 'coletando': true},
    ],
    'ruasReferencia': [
      {'id': 'rua1', 'pontos': points},
      {
        'id': 'vizinha',
        'pontos': [
          {'latitude': -1.4495, 'longitude': -48.5},
          {'latitude': -1.4495, 'longitude': -48.49},
        ],
      },
    ],
  };
  test('respeita calendário de Belém e vigência', () {
    final link = OperationalCollectionLink.fromMap(config());
    expect(link.available(now), true);
    expect(link.available(now.subtract(const Duration(days: 1))), false);
    expect(link.available(now.add(const Duration(days: 10))), false);
    // Domingo UTC ainda é sábado em Belém.
    expect(link.available(DateTime.utc(2026, 10, 11, 1)), true);
  });
  test('não aceita catálogo de teste ou aprovação ausente', () {
    for (final patch in [
      {'somenteTeste': true},
      {'catalogoAprovado': false},
      {'habilitado': false},
    ]) {
      expect(
        () => OperationalCollectionLink.fromMap({...config(), ...patch}),
        throwsFormatException,
      );
    }
  });
  test('rua vizinha, precisão ruim e posição antiga não são confirmadas', () {
    final link = OperationalCollectionLink.fromMap(config());
    TelemetryPoint point(double lat, double accuracy, DateTime time) =>
        TelemetryPoint(
          latitude: lat,
          longitude: -48.495,
          accuracy: accuracy,
          timestamp: time,
        );
    expect(link.matcher.match(point(-1.45, 3, now), now)?.passId, 'p1');
    expect(link.matcher.match(point(-1.4495, 3, now), now), isNull);
    expect(link.matcher.match(point(-1.45, 30, now), now), isNull);
    expect(
      link.matcher.match(
        point(-1.45, 3, now.subtract(const Duration(seconds: 31))),
        now,
      ),
      isNull,
    );
  });
  test('catálogo sem a rua atendida é recusado', () {
    final d = config();
    d['ruasReferencia'] = [
      {'id': 'outra', 'pontos': points},
    ];
    expect(() => OperationalCollectionLink.fromMap(d), throwsFormatException);
  });

  test('lado é relativo ao sentido e ida/volta são atendimentos distintos', () {
    final forward = CollectionStreetPass(
      id: 'ida',
      streetId: 'rua1',
      revision: 'r',
      geometry: const [LatLng(-1.45, -48.5), LatLng(-1.45, -48.49)],
      collecting: true,
      collectionSide: CollectionSide.right,
    );
    final reverse = CollectionStreetPass(
      id: 'volta',
      streetId: 'rua1',
      revision: 'r',
      geometry: forward.geometry.reversed.toList(),
      collecting: true,
      collectionSide: CollectionSide.right,
    );
    expect(forward.serves(const LatLng(-1.45003, -48.495)), true);
    expect(reverse.serves(const LatLng(-1.45003, -48.495)), false);
    expect(reverse.serves(const LatLng(-1.44997, -48.495)), true);
    expect(forward.serves(const LatLng(-1.45, -48.495)), false);
  });
  test(
    'calendário reúne linhas diversas, sem duplicar dias e sem bairro como vínculo',
    () {
      final configs = [
        {
          ...config(),
          'rotaId': 'linha1',
          'publicId': 'linha1',
          'diasSemana': [2],
        },
        {
          ...config(),
          'rotaId': 'linha2',
          'publicId': 'linha2',
          'diasSemana': [4],
        },
        {
          ...config(),
          'rotaId': 'linha3',
          'publicId': 'linha3',
          'diasSemana': [6, 2],
        },
      ];
      final links = configs.map(OperationalCollectionLink.fromMap).toList();
      final pickup = TelemetryPoint(
        latitude: -1.45,
        longitude: -48.495,
        accuracy: 3,
        timestamp: now,
      );
      final program = PickupProgram.resolve(links, pickup, now);
      expect(program.length, 3);
      expect(PickupProgram.days(program), [2, 4, 6]);
      expect(
        PickupProgram.resolve(
          links,
          TelemetryPoint(
            latitude: -1.4495,
            longitude: -48.495,
            accuracy: 3,
            timestamp: now,
          ),
          now,
        ),
        isEmpty,
      );
    },
  );
  test('passagem concluída não volta ao visitar novamente a mesma rua', () {
    final d = config();
    final passes = d['passagens'] as List;
    passes.add({
      'id': 'p2',
      'ruaId': 'rua1',
      'pontos': points.reversed.toList(),
      'coletando': true,
    });
    final link = OperationalCollectionLink.fromMap(d);
    final progress = OrderedCollectionProgress();
    TelemetryPoint point(double lon, int seconds) => TelemetryPoint(
      latitude: -1.45,
      longitude: lon,
      accuracy: 3,
      timestamp: now.add(Duration(seconds: seconds)),
    );
    expect(
      progress
          .accept(link.matcher, point(-48.49012, 0), now, 'session')
          ?.passId,
      'p1',
    );
    expect(
      progress
          .accept(
            link.matcher,
            point(-48.49002, 5),
            now.add(const Duration(seconds: 5)),
            'session',
          )
          ?.passId,
      'p1',
    );
    expect(
      progress
          .accept(
            link.matcher,
            point(-48.49015, 10),
            now.add(const Duration(seconds: 10)),
            'session',
          )
          ?.passId,
      'p2',
    );
    expect(
      progress
          .accept(
            link.matcher,
            point(-48.495, 15),
            now.add(const Duration(seconds: 15)),
            'session',
          )
          ?.passId,
      'p2',
    );
  });
  test('retomada do aplicativo ancora no trecho atual sem voltar atrás', () {
    final d = config();
    final secondStreet = [
      {'latitude': -1.452, 'longitude': -48.5},
      {'latitude': -1.452, 'longitude': -48.49},
    ];
    (d['passagens'] as List).add({
      'id': 'p2',
      'ruaId': 'rua2',
      'pontos': secondStreet,
      'coletando': true,
    });
    (d['ruasReferencia'] as List).add({'id': 'rua2', 'pontos': secondStreet});
    final link = OperationalCollectionLink.fromMap(d);
    final progress = OrderedCollectionProgress();
    TelemetryPoint point(double lat, int seconds) => TelemetryPoint(
      latitude: lat,
      longitude: -48.495,
      accuracy: 3,
      timestamp: now.add(Duration(seconds: seconds)),
    );

    expect(
      progress.accept(link.matcher, point(-1.452, 0), now, 'restored')?.passId,
      'p2',
    );
    expect(
      progress.accept(
        link.matcher,
        point(-1.45, 5),
        now.add(const Duration(seconds: 5)),
        'restored',
      ),
      isNull,
    );
  });
}
