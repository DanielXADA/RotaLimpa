import 'package:flutter_test/flutter_test.dart';
import 'package:coleta_gps/features/citizen/domain/collection_journey.dart';
import '../tool/alert_validation_fixture.dart';

void main() {
  test(
    'validação local percorre quatro etapas e retira acompanhamento após passagem',
    () {
      final fixture = AlertValidationFixture();
      final start = DateTime.utc(2026, 10, 24, 16);
      final visible = <CollectionJourneyStage>[];
      for (var i = 0; i < 6; i++) {
        fixture.step(start.add(Duration(seconds: i * 6)));
        if (fixture.mapAvailable) visible.add(fixture.journey.stage);
      }
      expect(fixture.emitted, [
        CollectionJourneyStage.started,
        CollectionJourneyStage.approaching,
        CollectionJourneyStage.imminent,
        CollectionJourneyStage.passed,
      ]);
      expect(
        visible,
        containsAll([
          CollectionJourneyStage.approaching,
          CollectionJourneyStage.imminent,
        ]),
      );
      expect(fixture.finished, true);
      expect(fixture.mapAvailable, false);
      expect(fixture.step(start.add(const Duration(seconds: 40))), isNull);
      expect(fixture.emitted.length, 4);
    },
  );
}
