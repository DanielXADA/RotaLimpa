import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:coleta_gps/widgets/citizen_collection_card.dart';
import 'package:coleta_gps/models/public_schedule.dart';

void main() {
  final schedule = PublicSchedule(
    id: 'sb',
    bairro: 'São Brás',
    diasSemana: [2, 4, 6],
    periodo: 'Horário variável',
    publicado: true,
  );
  testWidgets('Escolha de bairro salva e apresenta a programação da conta', (
    tester,
  ) async {
    final prefs = StreamController<String?>();
    addTearDown(prefs.close);
    String? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CitizenCollectionCard(
            schedules: Stream.value([schedule]),
            preference: prefs.stream,
            savePreference: (b) async {
              saved = b;
              prefs.add(b);
            },
          ),
        ),
      ),
    );
    prefs.add(null);
    await tester.pumpAndSettle();
    expect(
      find.text('Escolha seu bairro para acompanhar a programação.'),
      findsOneWidget,
    );
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('São Brás').last);
    await tester.pumpAndSettle();
    expect(saved, 'São Brás');
    expect(find.text('Terça • Quinta • Sábado'), findsOneWidget);
    expect(find.text('Horário variável'), findsOneWidget);
    expect(find.textContaining('19:30'), findsNothing);
  });
  testWidgets(
    'Retirada do cronograma preserva bairro e remove dias publicados',
    (tester) async {
      final schedules = StreamController<List<PublicSchedule>>();
      addTearDown(schedules.close);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CitizenCollectionCard(
              schedules: schedules.stream,
              preference: Stream.value('São Brás'),
            ),
          ),
        ),
      );
      schedules.add([schedule]);
      await tester.pumpAndSettle();
      expect(find.text('Terça • Quinta • Sábado'), findsOneWidget);
      schedules.add([]);
      await tester.pumpAndSettle();
      expect(find.text('São Brás'), findsOneWidget);
      expect(
        find.text('Programação ainda não disponível para este bairro.'),
        findsOneWidget,
      );
      expect(find.text('Terça • Quinta • Sábado'), findsNothing);
    },
  );
  testWidgets('Falha de consulta não é tratada como bairro sem programação', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CitizenCollectionCard(
            schedules: Stream.error(StateError('offline')),
            preference: Stream.value('São Brás'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Não foi possível consultar'), findsOneWidget);
    expect(
      find.text('Programação ainda não disponível para este bairro.'),
      findsNothing,
    );
  });
  testWidgets(
    'Endereço cadastrado preenche programação e oculta escolha repetida',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CitizenCollectionCard(
              schedules: Stream.value([schedule]),
              preference: Stream.value('Outro bairro'),
              registeredAddress: Stream.value('sao bras'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Terça • Quinta • Sábado'), findsOneWidget);
      expect(
        find.text('Programação vinculada ao endereço do cadastro.'),
        findsOneWidget,
      );
      expect(find.byType(DropdownButtonFormField<String>), findsNothing);
      expect(find.text('Outro bairro'), findsNothing);
    },
  );
}
