import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:coleta_gps/app/app_routes.dart';
import 'package:coleta_gps/screens/citizen_dashboard_screen.dart';
import 'package:coleta_gps/utils/app_theme.dart';
import 'package:coleta_gps/widgets/citizen_ui.dart';

void main() {
  setUpAll(() async {
    if (!const bool.fromEnvironment('CAPTURE_CITIZEN_UI')) return;
    final dir = Platform.environment['UI_FONT_DIR'];
    if (dir == null) throw StateError('Informe UI_FONT_DIR para a prévia.');
    for (final family in {
      'Roboto': ['roboto-regular.ttf', 'roboto-bold.ttf'],
      'MaterialIcons': ['materialicons-regular.otf'],
    }.entries) {
      final loader = FontLoader(family.key);
      for (final file in family.value) {
        loader.addFont(
          File(
            '$dir/$file',
          ).readAsBytes().then((bytes) => ByteData.sublistView(bytes)),
        );
      }
      await loader.load();
    }
  });
  for (final scenario in [
    (const Size(390, 844), 1.0),
    (const Size(320, 568), 1.6),
    (const Size(760, 360), 1.0),
  ]) {
    testWidgets(
      'painel legível e ações acessíveis em ${scenario.$1} fonte ${scenario.$2}',
      (tester) async {
        tester.view.physicalSize = scenario.$1;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final capture = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            theme: const bool.fromEnvironment('CAPTURE_CITIZEN_UI')
                ? AppTheme.build().copyWith(
                    appBarTheme: AppTheme.build().appBarTheme.copyWith(
                      titleTextStyle: const TextStyle(
                        fontFamily: 'Roboto',
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  )
                : AppTheme.build(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scenario.$2)),
              child: child!,
            ),
            home: RepaintBoundary(
              key: capture,
              child: CitizenDashboardScreen(
                nome: 'Eduardo',
                program: Stream.value([
                  {
                    'linhaNome': 'LINHA-01',
                    'diasSemana': [2, 4, 6],
                  },
                ]),
              ),
            ),
            routes: {
              AppRoutes.citizenSchedule: (_) =>
                  const Scaffold(body: Text('Cronograma aberto')),
            },
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Terça • Quinta • Sábado'), findsOneWidget);
        if (scenario.$1.width == 390 &&
            const bool.fromEnvironment('CAPTURE_CITIZEN_UI')) {
          final boundary =
              capture.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          await tester.runAsync(() async {
            final image = await boundary.toImage(pixelRatio: 2);
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            await File(
              'build/citizen-frontend-preview.png',
            ).writeAsBytes(data!.buffer.asUint8List());
            image.dispose();
          });
        }
        await tester.scrollUntilVisible(
          find.text('Ver programação completa'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Ver programação completa'));
        await tester.pumpAndSettle();
        expect(find.text('Dias de coleta do seu ponto'), findsOneWidget);
      },
    );
  }
  testWidgets('aviso urgente e retorno usam texto e ícone além da cor', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(),
        home: const Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                CitizenCollectionStatus(
                  title: 'Prepare seu descarte',
                  message: 'O caminhão está próximo do seu ponto.',
                  active: true,
                  urgent: true,
                ),
                CitizenCollectionStatus(
                  title: 'Passagem confirmada no seu ponto',
                  message: 'Seu lixo foi coletado?',
                  passed: true,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    expect(find.byIcon(Icons.notifications_active_rounded), findsOneWidget);
    expect(find.byIcon(Icons.task_alt_rounded), findsOneWidget);
    expect(find.text('Seu lixo foi coletado?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
