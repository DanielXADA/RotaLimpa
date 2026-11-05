import 'package:coleta_gps/models/admin_insights.dart';
import 'package:coleta_gps/models/admin_schedule_calendar.dart';
import 'package:coleta_gps/widgets/admin_schedule_calendar.dart';
import 'package:coleta_gps/widgets/admin_quick_navigation.dart';
import 'package:coleta_gps/widgets/admin_course_summary.dart';
import 'package:coleta_gps/widgets/admin_design.dart';
import 'package:coleta_gps/screens/admin_point_program_screen.dart';
import 'package:coleta_gps/models/point_program_overview.dart';
import 'package:coleta_gps/services/admin_point_program_service.dart';
import 'package:coleta_gps/utils/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

void main() {
  testWidgets(
    'programação filtra a página sem ocultar o contexto dos indicadores',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(administrative: true),
          home: Scaffold(
            body: AdminPointProgramScreen(
              load: (_) async => const PointProgramPage([
                PointProgramOverview(
                  id: 'a',
                  line: 'Linha São Brás',
                  days: [2],
                  residents: 1,
                  status: PointProgramStatus.pending,
                  reasons: ['Revisar percurso'],
                ),
                PointProgramOverview(
                  id: 'b',
                  line: 'Linha Marco',
                  days: [4],
                  residents: 2,
                  status: PointProgramStatus.ready,
                  reasons: [],
                ),
              ], null),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(TextField));
      await tester.enterText(find.byType(TextField), 'sao bras');
      await tester.pump();
      await tester.scrollUntilVisible(
        find.text('Linha São Brás'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Linha Marco'), findsNothing);
      expect(find.textContaining('1 de 2 vínculos exibidos'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  final monday = DateTime.utc(2026, 11, 2);
  test(
    'agenda usa dia operacional de Belém e recorrência ISO sem inventar atendimento',
    () {
      expect(
        operationalToday(DateTime.utc(2026, 11, 3, 1)),
        DateTime.utc(2026, 11, 2),
      );
      expect(weekMonday(DateTime.utc(2027, 1, 3)), DateTime.utc(2026, 12, 28));
      const recurring = AdminRecord('tqs', {
        'turno': 'Manhã',
        'diasSemana': [2, 4, 6],
      });
      expect(scaleOccursOn(recurring, monday), false);
      expect(
        scaleOccursOn(recurring, monday.add(const Duration(days: 1))),
        true,
      );
      expect(
        scaleOccursOn(
          const AdminRecord('unique', {'dataColeta': '2026-11-02'}),
          monday,
        ),
        true,
      );
      expect(
        scaleOccursOn(
          const AdminRecord('unique', {'dataColeta': '2026-11-03'}),
          monday,
        ),
        false,
      );
      expect(scaleOccursOn(const AdminRecord('undated', {}), monday), isNull);
      expect(
        scaleOccursOn(
          const AdminRecord('duplicate', {
            'turno': 'Manhã',
            'diasSemana': [1, 1],
          }),
          monday,
        ),
        isNull,
      );
      expect(
        scaleOccursOn(
          const AdminRecord('invalid', {'dataColeta': '2026-02-31'}),
          monday,
        ),
        isNull,
      );
      expect(
        scaleOccursOn(
          const AdminRecord('both', {
            'turno': 'Manhã',
            'diasSemana': [1],
            'dataColeta': '2026-11-02',
          }),
          monday,
        ),
        isNull,
      );
      expect(
        scaleOccursOn(
          const AdminRecord('archived', {
            'arquivado': true,
            'diasSemana': [1],
            'turno': 'Manhã',
          }),
          monday,
        ),
        false,
      );
    },
  );
  testWidgets(
    'agenda avança semana mantendo seleção e distingue registros sem calendário',
    (tester) async {
      DateTime? selected;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(administrative: true),
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, update) => SingleChildScrollView(
                child: AdminScheduleCalendar(
                  scales: const [
                    AdminRecord('valid', {
                      'turno': 'Manhã',
                      'diasSemana': [1],
                    }),
                    AdminRecord('undated', {}),
                  ],
                  now: DateTime.utc(2026, 11, 2, 15),
                  selected: selected,
                  onSelected: (day) => update(() => selected = day),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('02/11'));
      await tester.pump();
      expect(selected, monday);
      await tester.tap(find.byTooltip('Próxima semana'));
      await tester.pump();
      expect(selected, monday.add(const Duration(days: 7)));
      expect(
        find.textContaining('1 cadastro(s) sem calendário válido'),
        findsOneWidget,
      );
      await tester.tap(find.text('Todas as datas'));
      await tester.pump();
      expect(selected, isNull);
    },
  );
  testWidgets(
    'agenda compacta com fonte ampliada e tema escuro não transborda',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(
            administrative: true,
            brightness: Brightness.dark,
          ),
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(
              c,
            ).copyWith(textScaler: const TextScaler.linear(1.8)),
            child: child!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              child: AdminScheduleCalendar(
                scales: const [],
                selected: null,
                now: DateTime.utc(2026, 12, 31, 15),
                onSelected: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.textContaining('2026 / 2027'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'busca rápida aceita texto sem acento e Enter abre a área correspondente',
    (tester) async {
      int? selected;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  selected = await showAdminQuickNavigation(
                    context,
                    titles: [
                      'Configurações',
                      'Programação por ponto',
                      'Motoristas',
                    ],
                    icons: [Icons.settings, Icons.calendar_month, Icons.person],
                  );
                },
                child: const Text('Buscar'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Buscar'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'programacao');
      await tester.pump();
      expect(find.text('Programação por ponto'), findsOneWidget);
      expect(find.text('Motoristas'), findsNothing);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(selected, 1);
      expect(adminSearchText('  São Brás / CAMINHÃO  '), 'sao bras / caminhao');
    },
  );
  testWidgets(
    'resumo do traçado usa geometria e não informa liberação ou tempo fictício',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(administrative: true),
          home: const Scaffold(
            body: SingleChildScrollView(
              child: AdminCourseSummary(
                points: [LatLng(0, 0), LatLng(0, .001)],
                reviewed: false,
                saved: false,
                streets: ['Rua A', 'Rua A', 'Travessa B'],
              ),
            ),
          ),
        ),
      );
      expect(find.text('0.11 km de traçado'), findsOneWidget);
      expect(find.text('2 pontos'), findsOneWidget);
      expect(find.text('Em desenho'), findsOneWidget);
      expect(find.text('2 rua(s) sugerida(s)'), findsOneWidget);
      await tester.tap(find.text('2 rua(s) sugerida(s)'));
      await tester.pumpAndSettle();
      expect(find.text('Rua A'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('indicadores com três cartões preenchem a largura disponível', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AdminMetricGrid(
            children: [
              SizedBox(height: 50, key: ValueKey('one')),
              SizedBox(height: 50),
              SizedBox(height: 50),
            ],
          ),
        ),
      ),
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('one'))).width,
      greaterThan(450),
    );
    expect(tester.takeException(), isNull);
  });
}
