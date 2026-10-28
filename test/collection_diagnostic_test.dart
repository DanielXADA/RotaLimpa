import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:coleta_gps/models/collection_diagnostic.dart';
import 'package:coleta_gps/screens/admin_resident_diagnostic_screen.dart';
import 'package:coleta_gps/services/collection_diagnostic_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.utc(2026, 10, 24, 12);
  final point = {'latitude': -1.45, 'longitude': -48.495, 'precisao': 15};
  final geometry = [
    {'latitude': -1.45, 'longitude': -48.5},
    {'latitude': -1.45, 'longitude': -48.49},
  ];
  late Map<String, dynamic> cfg, binding, entry, live, calendar, scale;
  setUp(() {
    cfg = {
      'rotaId': 'r1',
      'publicId': 'r1',
      'escalaId': 's1',
      'motoristaUid': 'driver',
      'revisao': 'rev1',
      'linhaNome': 'LINHA-01',
      'habilitado': true,
      'catalogoAprovado': true,
      'somenteTeste': false,
      'validoDe': Timestamp.fromDate(now.subtract(const Duration(days: 1))),
      'validoAte': Timestamp.fromDate(now.add(const Duration(days: 10))),
      'diasSemana': [2, 4, 6],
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
    binding = {'moradorUid': 'u1', 'aprovado': true, 'pontoColeta': point};
    entry = {
      'configuracao': cfg,
      'passagensIds': ['p1'],
    };
    live = {
      ...cfg,
      'moradores': {'u1': true},
      'passagensPermitidas': {'p1': 'rua1'},
    };
    calendar = {
      'revisao': 'rev1',
      'diasSemana': [2, 4, 6],
      'validoAte': cfg['validoAte'],
    };
    scale = {
      'status': 'Ativa',
      'rotasIds': ['r1'],
      'diasSemana': [2, 4, 6],
      'motoristaUid': 'driver',
      'veiculoId': '',
      'identificadorExecucao': 'EXEC-123',
    };
  });
  CollectionDiagnostic evaluate({
    DateTime? time,
    Map<String, dynamic>? pickup,
    Map<String, dynamic>? telemetry,
    Map<String, dynamic>? execution,
  }) => CollectionDiagnostic.evaluate(
    uid: 'u1',
    routeId: 'r1',
    profile: {
      'endereco': {'pontoColeta': pickup ?? point},
    },
    binding: binding,
    entry: entry,
    liveLink: live,
    program: calendar,
    scale: scale,
    vehicle: null,
    execution: execution,
    telemetry: telemetry,
    now: time ?? now,
  );
  DiagnosticCheck check(CollectionDiagnostic report, String name) =>
      report.checks.singleWhere((c) => c.title == name);

  test(
    'atendimento válido separa cadastro pronto de execução ainda não iniciada',
    () {
      final report = evaluate();
      expect(
        report.checks.where((c) => c.status == DiagnosticStatus.blocked),
        isEmpty,
      );
      expect(check(report, 'Rua e lado atendido').status, DiagnosticStatus.ok);
      expect(
        check(report, 'Execução do caminhão').status,
        DiagnosticStatus.waiting,
      );
      expect(
        check(report, 'GPS público recente').status,
        DiagnosticStatus.waiting,
      );
    },
  );
  test('mudança de ponto exige nova aprovação', () {
    final report = evaluate(pickup: {...point, 'latitude': -1.449});
    expect(
      check(report, 'Associação aprovada').status,
      DiagnosticStatus.blocked,
    );
  });
  test('revisão ou calendário divergente não aparece aprovado', () {
    live['revisao'] = 'antiga';
    calendar['diasSemana'] = [1, 3, 5];
    final report = evaluate();
    expect(check(report, 'Vínculo publicado').status, DiagnosticStatus.blocked);
    expect(
      check(report, 'Calendário por ponto').status,
      DiagnosticStatus.blocked,
    );
  });
  test('escala cancelada e recurso ausente impedem operação', () {
    scale['status'] = 'Cancelada';
    expect(
      check(evaluate(), 'Escala e recurso operacional').status,
      DiagnosticStatus.blocked,
    );
    scale['status'] = 'Ativa';
    scale['veiculoId'] = 'v1';
    expect(
      check(evaluate(), 'Escala e recurso operacional').status,
      DiagnosticStatus.blocked,
    );
  });
  test('dia de Belém é usado mesmo depois da meia noite UTC', () {
    expect(
      check(
        evaluate(time: DateTime.utc(2026, 10, 25, 1)),
        'Coleta prevista hoje',
      ).status,
      DiagnosticStatus.ok,
    );
    expect(
      check(
        evaluate(time: DateTime.utc(2026, 10, 25, 4)),
        'Coleta prevista hoje',
      ).status,
      DiagnosticStatus.waiting,
    );
  });
  test('catálogo de teste falha sem tentar apresentar GPS como confirmado', () {
    cfg['somenteTeste'] = true;
    final report = evaluate();
    expect(
      check(report, 'Catálogo do percurso').status,
      DiagnosticStatus.blocked,
    );
    expect(report.checks.any((c) => c.title == 'GPS público recente'), isFalse);
  });
  test('posição recente de outra sessão não é GPS apto', () {
    final execution = {
      'municipioId': 1501402,
      'sessaoId': 'sessao1',
      'revisao': 'rev1',
      'iniciadoEm': Timestamp.fromDate(
        now.subtract(const Duration(minutes: 1)),
      ),
      'atualizadoEm': Timestamp.fromDate(now),
      'status': 'coletando',
    };
    final telemetry = {
      'municipioId': 1501402,
      'sessaoId': 'sessao2',
      'revisao': 'rev1',
      'passagemId': 'p1',
      'ruaId': 'rua1',
      'latitude': -1.45,
      'longitude': -48.495,
      'precisao': 5,
      'observadoEm': Timestamp.fromDate(now),
      'atualizadoEm': Timestamp.fromDate(now),
      'status': 'coletando',
      'publicado': true,
    };
    expect(
      check(
        evaluate(execution: execution, telemetry: telemetry),
        'GPS público recente',
      ).status,
      DiagnosticStatus.waiting,
    );
    telemetry['sessaoId'] = 'sessao1';
    expect(
      check(
        evaluate(execution: execution, telemetry: telemetry),
        'GPS público recente',
      ).status,
      DiagnosticStatus.ok,
    );
    telemetry['observadoEm'] = Timestamp.fromDate(
      now.subtract(const Duration(minutes: 2)),
    );
    expect(
      check(
        evaluate(execution: execution, telemetry: telemetry),
        'GPS público recente',
      ).status,
      DiagnosticStatus.waiting,
    );
  });
  testWidgets('consulta exibe relatório e alerta sobre limite da confirmação', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AdminResidentDiagnosticScreen(
          inspect: (email) async {
            expect(email, 'morador@example.com');
            return ResidentDiagnosticReport('Morador', now, [evaluate()]);
          },
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'morador@example.com');
    await tester.tap(find.text('Consultar atendimento'));
    await tester.pumpAndSettle();
    expect(find.text('LINHA-01'), findsOneWidget);
    expect(find.textContaining('Retrato do momento'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('GPS apto não confirma'),
      400,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.textContaining('GPS apto não confirma'), findsOneWidget);
  });
  testWidgets('falha não é apresentada como ausência de associação', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AdminResidentDiagnosticScreen(
          inspect: (_) async {
            throw FirebaseException(
              plugin: 'cloud_firestore',
              code: 'unavailable',
            );
          },
        ),
      ),
    );
    await tester.tap(find.text('Consultar atendimento'));
    await tester.pumpAndSettle();
    expect(find.textContaining('(unavailable)'), findsOneWidget);
    expect(find.text('LINHA-01'), findsNothing);
  });
}
