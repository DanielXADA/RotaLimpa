import 'package:coleta_gps/features/citizen/data/operational_gps_bridge.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('publicação do GPS operacional', () {
    test('sempre bloqueia uma operação simulada pelo próprio aplicativo', () {
      expect(
        blocksPublicGpsPublication(
          simulatedOperation: true,
          mockedGps: false,
          allowMockGpsValidation: true,
        ),
        isTrue,
      );
    });

    test('bloqueia GPS simulado em builds normais', () {
      expect(
        blocksPublicGpsPublication(
          simulatedOperation: false,
          mockedGps: true,
          allowMockGpsValidation: false,
        ),
        isTrue,
      );
    });

    test('libera GPS simulado somente na build de validação', () {
      expect(
        blocksPublicGpsPublication(
          simulatedOperation: false,
          mockedGps: true,
          allowMockGpsValidation: true,
        ),
        isFalse,
      );
    });

    test('libera GPS físico em qualquer build', () {
      expect(
        blocksPublicGpsPublication(
          simulatedOperation: false,
          mockedGps: false,
          allowMockGpsValidation: false,
        ),
        isFalse,
      );
    });
  });
}
