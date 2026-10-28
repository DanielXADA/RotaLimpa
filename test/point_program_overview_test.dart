import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:coleta_gps/models/point_program_overview.dart';
import 'package:coleta_gps/screens/admin_point_program_screen.dart';
import 'package:coleta_gps/services/admin_point_program_service.dart';
import 'package:coleta_gps/screens/citizen_schedule_screen.dart';

void main() {
  final now = DateTime.utc(2026, 10, 24, 12);
  late Map<String, dynamic> link, calendar, scale;
  setUp(() {
    final geometry = [
      {'latitude': -1.45, 'longitude': -48.5},
      {'latitude': -1.45, 'longitude': -48.49},
    ];
    link = {
      'rotaId': 'r1',
      'publicId': 'r1',
      'escalaId': 's1',
      'motoristaUid': 'd1',
      'linhaNome': 'LINHA-01',
      'revisao': 'rev1',
      'habilitado': true,
      'catalogoAprovado': true,
      'somenteTeste': false,
      'validoDe': Timestamp.fromDate(now.subtract(const Duration(days: 1))),
      'validoAte': Timestamp.fromDate(now.add(const Duration(days: 10))),
      'diasSemana': [2, 4, 6],
      'moradores': {'u1': true, 'u2': false},
      'passagens': [
        {'id': 'p1', 'ruaId': 'rua1', 'pontos': geometry, 'coletando': true},
      ],
      'ruasReferencia': [
        {'id': 'rua1', 'pontos': geometry},
      ],
      'cobertura': {
        'sudoeste': {'latitude': -1.46, 'longitude': -48.51},
        'nordeste': {'latitude': -1.44, 'longitude': -48.48},
      },
    };
    calendar = {
      'revisao': 'rev1',
      'validoAte': link['validoAte'],
      'diasSemana': [2, 4, 6],
    };
    scale = {
      'status': 'Ativa',
      'rotasIds': ['r1'],
      'diasSemana': [2, 4, 6],
    };
  });
  PointProgramOverview row() =>
      PointProgramOverview.evaluate('r1', link, calendar, scale, now);
  test(
    'calendário usa linha aprovada e conta somente autorizações verdadeiras',
    () {
      expect(row().status, PointProgramStatus.ready);
      expect(row().days, [2, 4, 6]);
      expect(row().residents, 1);
    },
  );
  test('cancelamento da escala torna atendimento pendente', () {
    scale['status'] = 'Cancelada';
    expect(row().status, PointProgramStatus.pending);
    expect(row().reasons.any((r) => r.contains('Escala')), isTrue);
  });
  test('mudança dos dias não reaproveita calendário antigo', () {
    scale['diasSemana'] = [1, 3, 5];
    expect(row().status, PointProgramStatus.pending);
    calendar['revisao'] = 'antiga';
    expect(row().reasons.any((r) => r.contains('Calendário')), isTrue);
  });
  test('vínculo expirado nunca é consistente', () {
    link['validoAte'] = Timestamp.fromDate(now);
    calendar['validoAte'] = link['validoAte'];
    expect(row().status, PointProgramStatus.expired);
  });
  test('escala ofertada distingue espera por motorista de ativação', () {
    scale['status'] = 'Disponível';
    scale['modoAtribuicao'] = 'reivindicacao';
    expect(row().status, PointProgramStatus.awaitingDriver);
  });
  test('catálogo ausente e dados inválidos são pendência', () {
    expect(
      PointProgramOverview.evaluate('r1', {}, null, null, now).status,
      PointProgramStatus.pending,
    );
  });
  testWidgets(
    'paginação solicita cursor e permite voltar sem acumular páginas',
    (tester) async {
      final calls = <String?>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AdminPointProgramScreen(
              load: (after) async {
                calls.add(after);
                return PointProgramPage([row()], after == null ? 'r1' : null);
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Calendário consistente'), findsOneWidget);
      await tester.ensureVisible(find.text('Próxima'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Próxima'));
      await tester.pumpAndSettle();
      expect(calls, [null, 'r1']);
      await tester.ensureVisible(find.text('Anterior'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anterior'));
      await tester.pumpAndSettle();
      expect(calls, [null, 'r1', null]);
    },
  );
  testWidgets('falha administrativa não parece calendário vazio', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AdminPointProgramScreen(
            load: (_) async {
              throw StateError('offline');
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Não foi possível consultar'), findsOneWidget);
    expect(find.textContaining('Nenhum vínculo publicado'), findsNothing);
  });
  testWidgets(
    'três linhas combinam dias sem apagar atendimentos no mesmo dia',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: CitizenScheduleScreen(
            program: Stream.value([
              {
                'linhaNome': 'LINHA-01',
                'diasSemana': [2],
              },
              {
                'linhaNome': 'LINHA-02',
                'diasSemana': [4, 6],
              },
              {
                'linhaNome': 'LINHA-03',
                'diasSemana': [6],
              },
            ]),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Terça • Quinta • Sábado'), findsOneWidget);
      expect(find.text('LINHA-02: Quinta • Sábado'), findsOneWidget);
      expect(find.text('LINHA-03: Sábado'), findsOneWidget);
    },
  );
  testWidgets(
    'erro posterior remove dias antigos em vez de confirmar atendimento',
    (tester) async {
      final stream = StreamController<List<Map<String, dynamic>>>();
      addTearDown(stream.close);
      await tester.pumpWidget(
        MaterialApp(home: CitizenScheduleScreen(program: stream.stream)),
      );
      stream.add([
        {
          'linhaNome': 'LINHA-01',
          'diasSemana': [2],
        },
      ]);
      await tester.pumpAndSettle();
      expect(find.text('LINHA-01: Terça'), findsOneWidget);
      stream.addError(StateError('offline'));
      await tester.pumpAndSettle();
      expect(find.text('LINHA-01: Terça'), findsNothing);
      expect(find.text('Tentar novamente'), findsOneWidget);
    },
  );
}
