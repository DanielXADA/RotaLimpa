import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../tool/road_route_device_validation.dart';

void main() {
  testWidgets('pausa congela o circuito e retomada chega a 100%', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: RouteValidationScreen()));
    await tester.pump(const Duration(milliseconds: 480));
    await tester.ensureVisible(find.text('Pausar simulação'));
    await tester.tap(find.text('Pausar simulação'));
    await tester.pump();
    final before = tester
        .widget<Text>(find.textContaining('Pontos validados:'))
        .data;
    await tester.pump(const Duration(seconds: 15));
    expect(
      tester.widget<Text>(find.textContaining('Pontos validados:')).data,
      before,
    );
    expect(find.text('Simulação pausada'), findsOneWidget);
    await tester.tap(find.text('Retomar simulação'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 20));
    expect(find.text('Simulação aprovada • 100%'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
