import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:coleta_gps/services/truck_device_service.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:coleta_gps/screens/driver_map_screen.dart';
import 'driver_map_screen_test.dart' as fixture;

// ignore: subtype_of_sealed_class
class _Db extends Fake implements FirebaseFirestore {}

class _Auth extends Fake implements FirebaseAuth {}

class UnboundDevice extends TruckDeviceService {
  UnboundDevice() : super(firestore: _Db(), auth: _Auth());
  @override
  Future<TruckBinding?> current() async => null;
  @override
  Future<String> requestPairing() async => 'A' * 48;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'identidade da instalação é estável e não depende do motorista',
    () async {
      SharedPreferences.setMockInitialValues({});
      final first = await TruckDeviceService.localInstallationId();
      expect(TruckDeviceService.validCode(first), isTrue);
      expect(await TruckDeviceService.localInstallationId(), first);
      expect(
        (await SharedPreferences.getInstance()).getString(
          'truck_installation_v1',
        ),
        first,
      );
    },
  );
  test('código normalizado e metadados não substituem identidade da rota', () {
    expect(TruckDeviceService.validCode('abc'), isFalse);
    expect(TruckDeviceService.normalizeCode('ab-cd ef'), 'ABCDEF');
    const binding = TruckBinding('device', 'truck', 'Caminhão 05', 'TN');
    expect(binding.executionFields, {
      'aparelhoId': 'device',
      'caminhaoId': 'truck',
      'caminhaoNome': 'Caminhão 05',
    });
    expect(binding.executionFields.containsKey('veiculoId'), isFalse);
  });
  testWidgets(
    'escala atribuída não libera operação sem identificar o aparelho',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: DriverMapScreen(
            emailUsuario: 'motorista@empresa.com',
            uidUsuario: 'driver',
            agora: () => DateTime(2026, 10, 6),
            routeService: fixture.FakeRoutes([fixture.etapa('Canudos')]),
            truckDeviceService: UnboundDevice(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Identifique este caminhão'), findsOneWidget);
      expect(find.text('Ordem de atendimento'), findsNothing);
      await tester.tap(find.text('Identificar este caminhão'));
      await tester.pumpAndSettle();
      expect(find.text('Copiar código'), findsOneWidget);
      expect(find.text('A' * 48), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
