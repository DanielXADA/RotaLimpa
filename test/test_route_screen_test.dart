import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:coleta_gps/screens/test_route_screen.dart';
import 'package:coleta_gps/features/tracking/presentation/widgets/app_drawer.dart';

Future<void> tap(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label));
  await tester.tap(find.text(label));
  await tester.pump();
}

void main() {
  testWidgets('abrir teste não inicia simulação e exige ação explícita', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: TestRouteScreen()));
    await tester.pump(const Duration(seconds: 20));
    expect(find.text('Pronto para simular'), findsOneWidget);
    expect(find.text('Pontos validados: 0/69'), findsOneWidget);
    await tap(tester, 'Iniciar simulação');
    await tester.pump(const Duration(milliseconds: 750));
    expect(find.text('Pontos validados: 3/69'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('pausa mantém progresso e retomada conclui circuito', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: TestRouteScreen()));
    await tap(tester, 'Iniciar simulação');
    await tester.pump(const Duration(milliseconds: 750));
    await tap(tester, 'Pausar simulação');
    final before = tester
        .widget<Text>(find.textContaining('Pontos validados:'))
        .data;
    await tester.pump(const Duration(seconds: 20));
    expect(
      tester.widget<Text>(find.textContaining('Pontos validados:')).data,
      before,
    );
    await tap(tester, 'Retomar simulação');
    await tester.pump(const Duration(seconds: 20));
    expect(find.text('Simulação concluída • 100%'), findsOneWidget);
    await tap(tester, 'Reiniciar teste');
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Pontos validados: 0/69'), findsOneWidget);
    expect(find.text('Iniciar simulação'), findsOneWidget);
  });
  testWidgets('segundo plano pausa e retorno não retoma automaticamente', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: TestRouteScreen()));
    await tap(tester, 'Iniciar simulação');
    await tester.pump(const Duration(milliseconds: 500));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    final before = tester
        .widget<Text>(find.textContaining('Pontos validados:'))
        .data;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 20));
    expect(find.text('Simulação pausada'), findsOneWidget);
    expect(
      tester.widget<Text>(find.textContaining('Pontos validados:')).data,
      before,
    );
  });
  testWidgets('sair durante simulação cancela atualizações', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: TestRouteScreen()));
    await tap(tester, 'Iniciar simulação');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 20));
    expect(tester.takeException(), isNull);
  });
  testWidgets('menu do motorista abre percurso de teste parado', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(drawer: AppDrawer(), body: Text('Início')),
      ),
    );
    tester.state<ScaffoldState>(find.byType(Scaffold)).openDrawer();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Percurso de teste'));
    await tester.tap(find.text('Percurso de teste'));
    await tester.pumpAndSettle();
    expect(find.byType(TestRouteScreen), findsOneWidget);
    expect(find.text('Pronto para simular'), findsOneWidget);
  });
}
