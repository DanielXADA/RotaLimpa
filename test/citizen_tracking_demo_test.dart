import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:coleta_gps/features/tracking/domain/models/telemetry_point.dart';
import 'package:coleta_gps/features/citizen/domain/collection_approach.dart';
import 'package:coleta_gps/features/citizen/domain/collection_street_matcher.dart';
import 'package:coleta_gps/features/citizen/domain/citizen_collection_demo.dart';
import 'package:coleta_gps/screens/citizen_tracking_test_screen.dart';

void main() {
  final now = DateTime.utc(2026, 10, 5, 15);
  final road = [const LatLng(-1.45, -48.5), const LatLng(-1.45, -48.49)];
  final pass = CollectionStreetPass(
    id: 'p1',
    streetId: 'street1',
    revision: 'v1',
    geometry: road,
    collecting: true,
  );
  CollectionStreetMatcher matcher({
    List<ReferenceStreet>? roads,
    List<CollectionStreetPass>? passes,
  }) => CollectionStreetMatcher(
    passes: passes ?? [pass],
    referenceStreets: roads ?? [ReferenceStreet(id: 'street1', geometry: road)],
    coverage: LatLngBounds(
      southwest: const LatLng(-1.46, -48.51),
      northeast: const LatLng(-1.44, -48.48),
    ),
  );
  TelemetryPoint point({
    double lat = -1.45,
    double lon = -48.498,
    double accuracy = 3,
    int age = 0,
  }) => TelemetryPoint(
    latitude: lat,
    longitude: lon,
    accuracy: accuracy,
    timestamp: now.subtract(Duration(seconds: age)),
  );
  test(
    'GPS se associa à passagem somente com rua e cobertura correspondentes',
    () {
      final matched = matcher().match(point(), now);
      expect(matched?.passId, 'p1');
      expect(matched?.confirmed, true);
      expect(matcher().match(point(lat: -1.47), now), isNull);
      expect(matcher().match(point(lat: double.nan), now), isNull);
      expect(matcher().match(point(lon: 181), now), isNull);
      expect(matcher(roads: []).match(point(), now), isNull);
      expect(matcher().match(point(), now, activePassId: 'unknown'), isNull);
    },
  );
  test(
    'rua paralela próxima e cruzamento bloqueiam associação, mesmo sobre a rota',
    () {
      final parallel = ReferenceStreet(
        id: 'street2',
        geometry: const [LatLng(-1.4501, -48.5), LatLng(-1.4501, -48.49)],
      );
      expect(
        matcher(
          roads: [
            ReferenceStreet(id: 'street1', geometry: road),
            parallel,
          ],
        ).match(point(), now),
        isNull,
      );
      final crossing = ReferenceStreet(
        id: 'street2',
        geometry: const [LatLng(-1.451, -48.498), LatLng(-1.449, -48.498)],
      );
      expect(
        matcher(
          roads: [
            ReferenceStreet(id: 'street1', geometry: road),
            crossing,
          ],
        ).match(point(), now),
        isNull,
      );
    },
  );
  test(
    'jitter, horário e múltiplas passagens não viram confirmação indevida',
    () {
      for (final accuracy in [0.0, 16.0, double.nan]) {
        expect(matcher().match(point(accuracy: accuracy), now), isNull);
      }
      for (final age in [-1, 31]) {
        expect(matcher().match(point(age: age), now), isNull);
      }
      final repeated = CollectionStreetPass(
        id: 'p2',
        streetId: 'street1',
        revision: 'v1',
        geometry: road,
        collecting: true,
      );
      final m = matcher(passes: [pass, repeated]);
      expect(m.match(point(), now), isNull);
      expect(m.match(point(), now, activePassId: 'p1')?.passId, 'p1');
    },
  );
  test(
    'adaptador consome TelemetryPoint e não cria amostra para GPS incerto',
    () {
      final adapter = CollectionGpsAdapter(matcher());
      expect(
        adapter
            .sample(point(), now: now, sessionId: 's1', activePassId: 'p1')
            ?.location
            .accuracy,
        3,
      );
      expect(
        adapter.sample(
          point(accuracy: 30),
          now: now,
          sessionId: 's1',
          activePassId: 'p1',
        ),
        isNull,
      );
      expect(
        adapter.sample(point(), now: now, sessionId: '', activePassId: 'p1'),
        isNull,
      );
    },
  );
  test(
    'circuito real salvo percorre produtor, contrato, consumidor, aviso e término em memória',
    () {
      final demo = CitizenCollectionDemo();
      var mapSeen = false;
      for (var i = 0; !demo.finished; i++) {
        demo.step(now.add(Duration(seconds: i)));
        mapSeen |= demo.showMap;
      }
      expect(demo.fixture.passes.length, 4);
      expect(demo.fixture.matcher.referenceStreets.length, 113);
      expect(demo.alerts, 1);
      expect(mapSeen, true);
      expect(demo.showMap, false);
      demo.reset();
      expect(demo.alerts, 0);
      expect(demo.cursor, 0);
    },
  );
  test('pausa interrompe acompanhamento e reinício limpa aviso', () {
    final demo = CitizenCollectionDemo();
    for (var i = 0; i < 20 && !demo.showMap; i++) {
      demo.step(now.add(Duration(seconds: i)));
    }
    expect(demo.showMap, true);
    final cursor = demo.cursor;
    demo.pause();
    demo.step(now.add(const Duration(seconds: 25)));
    expect(demo.cursor, cursor);
    expect(demo.showMap, false);
    demo.resume();
    demo.step(now.add(const Duration(seconds: 26)));
    expect(demo.showMap, false); // Nova amostra sozinha não confirma avanço.
    demo.reset();
    expect(demo.alerts, 0);
    expect(demo.showMap, false);
  });
  testWidgets('tela identifica simulação e só apresenta mapa após aviso', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: CitizenTrackingTestScreen()),
    );
    expect(find.text('SIMULAÇÃO LOCAL'), findsOneWidget);
    expect(find.text('Acompanhamento após o aviso'), findsNothing);
    await tester.ensureVisible(find.text('Iniciar teste'));
    await tester.tap(find.text('Iniciar teste'));
    await tester.pump();
    for (
      var i = 0;
      i < 20 && find.text('Acompanhamento após o aviso').evaluate().isEmpty;
      i++
    ) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.text('Acompanhamento após o aviso'), findsOneWidget);
    expect(find.text('Avisos neste teste: 1'), findsOneWidget);
    await tester.ensureVisible(find.text('Pausar teste'));
    await tester.tap(find.text('Pausar teste'));
    await tester.pump();
    expect(find.text('Acompanhamento após o aviso'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}
