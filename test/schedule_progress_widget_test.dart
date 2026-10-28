import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:coleta_gps/models/collection_route_model.dart';
import 'package:coleta_gps/screens/driver_map_screen.dart';
import 'package:coleta_gps/services/route_service.dart';
import 'package:coleta_gps/services/schedule_progress_service.dart';
import 'schedule_progress_test.dart' as fixture;

class Routes extends RouteService {
  final List<CollectionRouteModel> values;
  Routes(this.values);
  @override
  Future<List<CollectionRouteModel>> listarRotasDoMotorista(
    String email,
  ) async => values;
}

void main() {
  testWidgets('tela distingue atendimento encerrado parcialmente', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: DriverMapScreen(
          requireDevice: false,
          emailUsuario: fixture.route.emailMotorista,
          uidUsuario: 'a',
          agora: () => fixture.day,
          routeService: Routes([fixture.route]),
          progressService: ScheduleProgressService(
            loader: (_, ids, day) async => [
              fixture.row(fixture.snapshot(completed: true, receipt: true)),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1 de 1 atendimentos encerrados'), findsOneWidget);
    expect(find.text('1 atendimento encerrado parcialmente'), findsOneWidget);
    expect(find.text('Dados deste aparelho'), findsOneWidget);
    expect(find.textContaining('Encerrada parcialmente • 40%'), findsOneWidget);
  });
  testWidgets(
    'dia sem escala mantém pendência anterior acessível sem overflow',
    (tester) async {
      tester.view.physicalSize = const Size(360, 400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final routes = List.generate(
        8,
        (i) => CollectionRouteModel.fromMap({
          ...fixture.route.toMap(),
          'id': 'r$i',
          'bairro': 'Bairro $i',
          'diasSemana': [2, 4, 6],
        }),
      );
      final rows = routes
          .map(
            (r) => {
              'routeId': r.id,
              'active': true,
              'snapshot': fixture.snapshot(start: DateTime(2026, 10, 3, 8)),
            },
          )
          .toList();
      await tester.pumpWidget(
        MaterialApp(
          home: DriverMapScreen(
            requireDevice: false,
            emailUsuario: fixture.route.emailMotorista,
            uidUsuario: 'a',
            agora: () => fixture.day,
            routeService: Routes(routes),
            progressService: ScheduleProgressService(
              loader: (_, ids, day) async => rows,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Coletas anteriores pendentes'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -900),
      );
      await tester.pumpAndSettle();
      expect(find.text('Ver escala da semana'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
