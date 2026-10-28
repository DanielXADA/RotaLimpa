import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:coleta_gps/models/public_schedule.dart';
import 'package:coleta_gps/screens/citizen_schedule_screen.dart';

void main() {
  PublicSchedule example() => PublicSchedule(
    id: 'sb',
    bairro: 'São Brás',
    diasSemana: [6, 2, 4],
    periodo: 'Horário variável',
    publicado: true,
  );
  test('Publicação possui apenas campos públicos e dias ordenados', () {
    final s = example();
    expect(s.diasSemana, [2, 4, 6]);
    expect(s.diasDescricao, 'Terça • Quinta • Sábado');
    expect(
      s.toMap().keys,
      unorderedEquals([
        'municipioId',
        'bairro',
        'diasSemana',
        'periodo',
        'publicado',
      ]),
    );
    expect(PublicSchedule.fromMap(s.id, s.toMap()).bairro, 'São Brás');
  });
  test(
    'Rejeita bairro vazio, dias duplicados e inválidos, período ou município incorretos',
    () {
      for (final days in [
        <int>[],
        [0],
        [8],
        [2, 2],
      ]) {
        expect(
          () => PublicSchedule(
            id: 'x',
            bairro: 'São Brás',
            diasSemana: days,
            periodo: 'Horário variável',
            publicado: true,
          ),
          throwsFormatException,
        );
      }
      expect(
        () => PublicSchedule.fromMap('x', {
          ...example().toMap(),
          'municipioId': 1,
        }),
        throwsFormatException,
      );
      expect(
        () => PublicSchedule.fromMap('x', {...example().toMap(), 'bairro': ''}),
        throwsFormatException,
      );
      expect(
        () => PublicSchedule.fromMap('x', {
          ...example().toMap(),
          'periodo': '19:30',
        }),
        throwsFormatException,
      );
    },
  );
  testWidgets('Cidadão exibe publicação sem inventar horário de chegada', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: CitizenScheduleScreen(
          program: Stream.value([
            {
              'id': 'linha1',
              'linhaNome': 'LINHA-01',
              'diasSemana': [2, 4, 6],
            },
          ]),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('LINHA-01'), findsOneWidget);
    expect(find.text('Terça • Quinta • Sábado'), findsOneWidget);
    expect(find.textContaining('O horário depende'), findsOneWidget);
    expect(find.textContaining('19:30'), findsNothing);
  });
  testWidgets(
    'Falha de consulta não é apresentada como ausência de cronograma',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: CitizenScheduleScreen(
            program: Stream.error(StateError('offline')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Não foi possível consultar a programação'),
        findsOneWidget,
      );
      expect(find.text('Cronograma ainda não publicado'), findsNothing);
    },
  );
}
