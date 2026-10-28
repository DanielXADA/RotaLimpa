import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:coleta_gps/features/citizen/domain/collection_approach.dart';

void main() {
  final now = DateTime.utc(2026, 10, 5, 15);
  final pass = CollectionStreetPass(
    id: 'rua-a-passagem-1',
    streetId: 'rua-a',
    revision: 'v1',
    geometry: const [LatLng(-1.45, -48.5), LatLng(-1.45, -48.49)],
    collecting: true,
  );
  MatchedCollectionPosition position(
    double longitude, {
    double latitude = -1.45,
    String street = 'rua-a',
    String id = 'rua-a-passagem-1',
    String revision = 'v1',
    bool confirmed = true,
    double accuracy = 3,
    int age = 0,
  }) => MatchedCollectionPosition(
    position: LatLng(latitude, longitude),
    accuracy: accuracy,
    observedAt: now.subtract(Duration(seconds: age)),
    passId: id,
    streetId: street,
    revision: revision,
    confirmed: confirmed,
  );
  CitizenTruckSample truck(
    MatchedCollectionPosition p, {
    String session = 's1',
    bool collecting = true,
  }) => CitizenTruckSample(
    location: p,
    sessionId: session,
    collecting: collecting,
  );
  CollectionApproach evaluate({
    MatchedCollectionPosition? citizen,
    CitizenTruckSample? current,
    CitizenTruckSample? previous,
    CollectionStreetPass? route,
  }) => const CollectionApproachEvaluator().evaluate(
    pass: route ?? pass,
    citizen: citizen ?? position(-48.497),
    current: current ?? truck(position(-48.498)),
    previous: previous ?? truck(position(-48.4983, age: 5)),
    now: now,
  );

  test('aviso exige mesma rua e avanço; mede distância pelo trecho', () {
    final result = evaluate();
    expect(result.status, ApproachStatus.approaching);
    expect(result.distanceAlongStreet, closeTo(111, 1));
  });
  test('rua paralela ou associação não confirmada não dispara', () {
    expect(
      evaluate(current: truck(position(-48.498, street: 'rua-b'))).eligible,
      false,
    );
    expect(
      evaluate(citizen: position(-48.497, confirmed: false)).eligible,
      false,
    );
    expect(
      evaluate(current: truck(position(-48.498, latitude: -1.4503))).status,
      ApproachStatus.uncertainLocation,
    );
  });
  test('GPS impreciso, ausente, antigo ou do futuro não dispara', () {
    for (final accuracy in [0.0, -1.0, 30.0, double.nan, double.infinity]) {
      expect(
        evaluate(citizen: position(-48.497, accuracy: accuracy)).eligible,
        false,
      );
    }
    expect(
      evaluate(citizen: position(-48.497, age: 31)).status,
      ApproachStatus.staleLocation,
    );
    expect(
      evaluate(current: truck(position(-48.498, age: -1))).eligible,
      false,
    );
    expect(
      evaluate(previous: truck(position(-48.4983, age: 25))).eligible,
      false,
    );
  });
  test('caminhão parado, reverso ou ruído GPS não avisa', () {
    for (final longitude in [-48.498, -48.4978, -48.49801]) {
      expect(
        evaluate(previous: truck(position(longitude, age: 5))).status,
        ApproachStatus.notAdvancing,
      );
    }
  });
  test('depois da passagem não avisa; limite depende do caminho', () {
    expect(
      evaluate(current: truck(position(-48.496))).status,
      ApproachStatus.alreadyPassed,
    );
    expect(evaluate(citizen: position(-48.493)).status, ApproachStatus.tooFar);
    final bent = CollectionStreetPass(
      id: pass.id,
      streetId: pass.streetId,
      revision: pass.revision,
      collecting: true,
      geometry: const [
        LatLng(-1.45, -48.5),
        LatLng(-1.45, -48.497),
        LatLng(-1.447, -48.497),
        LatLng(-1.447, -48.498),
      ],
    );
    // Posições próximas no mapa, mas separadas por >600 m de percurso.
    expect(
      evaluate(
        route: bent,
        citizen: position(-48.498, latitude: -1.447),
      ).status,
      ApproachStatus.tooFar,
    );
  });
  test('mudança de sessão, revisão ou passagem bloqueia a comparação', () {
    expect(
      evaluate(
        previous: truck(position(-48.4983, age: 5), session: 's2'),
      ).eligible,
      false,
    );
    expect(
      evaluate(citizen: position(-48.497, revision: 'v2')).eligible,
      false,
    );
    expect(
      evaluate(citizen: position(-48.497, id: 'rua-a-passagem-2')).eligible,
      false,
    );
    expect(
      evaluate(current: truck(position(-48.498), collecting: false)).eligible,
      false,
    );
    expect(
      const CollectionApproachEvaluator()
          .evaluate(
            pass: pass,
            citizen: position(-48.497),
            current: truck(position(-48.498)),
            previous: null,
            now: now,
          )
          .eligible,
      false,
    );
  });
  test('geometria que volta pela mesma rua exige desambiguação', () {
    final loop = CollectionStreetPass(
      id: pass.id,
      streetId: pass.streetId,
      revision: pass.revision,
      collecting: true,
      geometry: const [
        LatLng(-1.45, -48.5),
        LatLng(-1.45, -48.49),
        LatLng(-1.45, -48.5),
      ],
    );
    expect(evaluate(route: loop).status, ApproachStatus.ambiguousGeometry);
  });
  test('geometria ausente ou sem extensão não dispara', () {
    for (final geometry in <List<LatLng>>[
      [],
      [const LatLng(-1.45, -48.5)],
      [const LatLng(-1.45, -48.5), const LatLng(-1.45, -48.5)],
    ]) {
      expect(
        evaluate(
          route: CollectionStreetPass(
            id: pass.id,
            streetId: pass.streetId,
            revision: pass.revision,
            collecting: true,
            geometry: geometry,
          ),
        ).eligible,
        false,
      );
    }
  });
  test(
    'um aviso por sessão e passagem; resultado inválido não consome aviso',
    () {
      final gate = CollectionAlertGate();
      expect(
        gate.take(
          const CollectionApproach(ApproachStatus.tooFar),
          sessionId: 's1',
          pass: pass,
        ),
        false,
      );
      expect(gate.take(evaluate(), sessionId: 's1', pass: pass), true);
      expect(gate.take(evaluate(), sessionId: 's1', pass: pass), false);
      expect(gate.take(evaluate(), sessionId: 's2', pass: pass), true);
    },
  );
}
