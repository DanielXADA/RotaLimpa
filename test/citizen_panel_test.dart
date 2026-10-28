import 'package:coleta_gps/app/product_scope.dart';
import 'package:coleta_gps/features/tracking/presentation/widgets/app_drawer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:coleta_gps/app/app_routes.dart';
import 'package:coleta_gps/screens/citizen_dashboard_screen.dart';
import 'package:coleta_gps/screens/citizen_schedule_screen.dart';

void main() {
  testWidgets('Menu do cidadão mantém área correta sem perfil carregado', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProductScope(
        audience: AppAudience.citizen,
        child: MaterialApp(
          home: Scaffold(drawer: AppDrawer(), body: SizedBox()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    tester.state<ScaffoldState>(find.byType(Scaffold)).openDrawer();
    await tester.pumpAndSettle();
    expect(find.text('Minha Coleta'), findsOneWidget);
    expect(find.text('Minha escala'), findsNothing);
    expect(find.text('Percurso de teste'), findsNothing);
    expect(
      find.text('Teste de proximidade'),
      const bool.fromEnvironment('PROXIMITY_TEST_ENABLED')
          ? findsOneWidget
          : findsNothing,
    );
    await tester.tap(find.text('Cronograma de Coleta'));
    await tester.pumpAndSettle();
    expect(find.byType(CitizenScheduleScreen), findsOneWidget);
  });
  testWidgets('Painel não apresenta exemplo como horário ou caminhão ativo', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: CitizenDashboardScreen(
          email: 'teste@exemplo.com',
          nome: 'Morador',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Não foi possível consultar a programação'),
      findsOneWidget,
    );
    expect(find.textContaining('19:30'), findsNothing);
    expect(find.text('Caminhão de Coleta Ativo no Bairro'), findsNothing);
    expect(find.byType(Switch), findsNothing);
  });
  testWidgets(
    'Cronograma do cidadão abre estado público sem escala de motorista',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) =>
              ProductScope(audience: AppAudience.citizen, child: child!),
          home: const CitizenDashboardScreen(email: 'teste@exemplo.com'),
          routes: {
            AppRoutes.citizenSchedule: (_) =>
                CitizenScheduleScreen(program: Stream.value(const [])),
          },
        ),
      );
      await tester.pumpAndSettle();
      tester.state<ScaffoldState>(find.byType(Scaffold).first).openDrawer();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cronograma de Coleta'));
      await tester.pumpAndSettle();
      expect(find.byType(CitizenScheduleScreen), findsOneWidget);
      expect(find.text('Minhas Rotas da Semana'), findsNothing);
    },
  );
}
