import 'package:flutter_test/flutter_test.dart';
import 'package:coleta_gps/features/citizen/domain/collection_journey.dart';
import 'package:coleta_gps/features/citizen/domain/collection_approach.dart';

void main() {
  final now = DateTime(2026, 10, 8);
  test('Etapas avançam uma vez, passagem não reabre com ruído', () {
    final journey = CollectionJourney();
    CollectionJourneyStage? update(
      ApproachStatus status,
      double distance,
      int second,
    ) => journey.update(
      CollectionApproach(status, distance),
      key: 'session',
      observedAt: now.add(Duration(seconds: second)),
    );
    expect(
      update(ApproachStatus.tooFar, 500, 0),
      CollectionJourneyStage.started,
    );
    expect(update(ApproachStatus.tooFar, 450, 1), isNull);
    expect(
      update(ApproachStatus.approaching, 250, 2),
      CollectionJourneyStage.approaching,
    );
    expect(
      update(ApproachStatus.approaching, 75, 3),
      CollectionJourneyStage.imminent,
    );
    expect(update(ApproachStatus.approaching, 100, 4), isNull);
    expect(update(ApproachStatus.alreadyPassed, -40, 5), isNull);
    expect(update(ApproachStatus.alreadyPassed, -40, 5), isNull);
    expect(
      update(ApproachStatus.alreadyPassed, -40, 6),
      CollectionJourneyStage.passed,
    );
    expect(update(ApproachStatus.approaching, 40, 7), isNull);
    expect(journey.stage, CollectionJourneyStage.passed);
  });
  test('Rua incorreta e GPS antigo não iniciam nem confirmam passagem', () {
    final journey = CollectionJourney();
    for (final status in [
      ApproachStatus.wrongStreet,
      ApproachStatus.staleLocation,
      ApproachStatus.uncertainLocation,
      ApproachStatus.notAdvancing,
    ]) {
      expect(
        journey.update(CollectionApproach(status), key: 's', observedAt: now),
        isNull,
      );
    }
    expect(journey.stage, CollectionJourneyStage.waiting);
  });
  test(
    'selecionar nova ocorrência exibe espera antes do GPS e mantém deduplicação',
    () {
      final journey = CollectionJourney();
      journey.update(
        const CollectionApproach(ApproachStatus.tooFar),
        key: 'old',
        observedAt: now,
      );
      journey.select('new');
      expect(journey.stage, CollectionJourneyStage.waiting);
      expect(
        journey.update(
          const CollectionApproach(ApproachStatus.tooFar),
          key: 'new',
          observedAt: now,
        ),
        CollectionJourneyStage.started,
      );
      journey.select('old');
      expect(journey.stage, CollectionJourneyStage.started);
      expect(
        journey.update(
          const CollectionApproach(ApproachStatus.tooFar),
          key: 'old',
          observedAt: now,
        ),
        isNull,
      );
    },
  );
  test('Nova sessão reinicia e reconexão preserva deduplicação', () {
    final journey = CollectionJourney();
    expect(
      journey.update(
        const CollectionApproach(ApproachStatus.tooFar, 500),
        key: 's1',
        observedAt: now,
      ),
      CollectionJourneyStage.started,
    );
    expect(
      journey.update(
        const CollectionApproach(ApproachStatus.tooFar, 500),
        key: 's2',
        observedAt: now,
      ),
      CollectionJourneyStage.started,
    );
    expect(
      journey.update(
        const CollectionApproach(ApproachStatus.tooFar, 500),
        key: 's1',
        observedAt: now,
      ),
      isNull,
    );
  });
  test('Jitter no ponto e intervalo antigo não confirmam passagem', () {
    final journey = CollectionJourney();
    CollectionJourneyStage? passed(double distance, int second) =>
        journey.update(
          CollectionApproach(ApproachStatus.alreadyPassed, distance),
          key: 's',
          observedAt: now.add(Duration(seconds: second)),
        );
    expect(passed(-10, 0), isNull);
    expect(passed(-40, 1), isNull);
    expect(passed(-40, 30), isNull);
    expect(journey.stage, CollectionJourneyStage.waiting);
    expect(passed(-40, 34), CollectionJourneyStage.passed);
  });
}
