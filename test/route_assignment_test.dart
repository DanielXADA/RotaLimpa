import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:coleta_gps/models/collection_route_model.dart';
import 'package:coleta_gps/services/route_service.dart';
import 'package:coleta_gps/screens/weekly_routes_screen.dart';

CollectionRouteModel rota(
  String id, {
  String email = 'saobras@empresa.com',
  DateTime? data,
  String status = 'Pendente',
}) => CollectionRouteModel(
  id: id,
  dia: 'Rota de hoje',
  bairro: id,
  tempoEstimado: '3h',
  motorista: 'Motorista',
  emailMotorista: email,
  veiculo: 'Caminhão 05',
  turno: 'Manhã',
  dataColeta: data,
  status: status,
);

class FakeRoutes extends RouteService {
  List<CollectionRouteModel> values;
  int calls = 0;
  String? emailRecebido;
  FakeRoutes(this.values);
  @override
  Future<List<CollectionRouteModel>> listarRotasDoMotorista(
    String email,
  ) async {
    calls++;
    emailRecebido = email;
    return values;
  }
}

void main() {
  testWidgets(
    'escala semanal mostra dias e horário variável isolados pelo UID',
    (tester) async {
      final own = CollectionRouteModel.fromMap({
        ...rota('São Brás').toMap(),
        'motoristaUid': 'driver',
        'diasSemana': [2, 4, 6],
        'horarioVariavel': true,
      });
      final foreign = CollectionRouteModel.fromMap({
        ...rota('Alheia').toMap(),
        'motoristaUid': 'other',
        'diasSemana': [2, 4, 6],
      });
      await tester.pumpWidget(
        MaterialApp(
          home: WeeklyRoutesScreen(
            routeService: FakeRoutes([own, foreign]),
            emailAtual: () => 'saobras@empresa.com',
            uidAtual: () => 'driver',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Terça, Quinta, Sábado'), findsOneWidget);
      expect(
        find.textContaining('conforme as rotas anteriores'),
        findsOneWidget,
      );
      expect(find.textContaining('Alheia'), findsNothing);
    },
  );
  final hoje = DateTime(2026, 10, 3);
  test('seleção usa motorista e data, com prioridade sobre rota antiga', () {
    final values = [
      rota('legado'),
      rota('outro', email: 'centro@empresa.com', data: hoje),
      rota('amanha', data: DateTime(2026, 10, 4)),
      rota('hoje', data: hoje),
    ];
    expect(
      RouteService.selecionarRotaDoDia(
        values,
        ' SAOBRAS@EMPRESA.COM ',
        hoje,
      )?.id,
      'hoje',
    );
    expect(RouteService.selecionarRotaDoDia(values, '', hoje), isNull);
  });
  test('não seleciona rota de outra data, cancelada ou concluída', () {
    final values = [
      rota('ontem', data: DateTime(2026, 10, 2)),
      rota('cancelada', data: hoje, status: 'Cancelada'),
      rota('concluida', data: hoje, status: 'Concluída'),
    ];
    expect(
      RouteService.selecionarRotaDoDia(values, 'saobras@empresa.com', hoje),
      isNull,
    );
  });
  test('compatibilidade mantém rota antiga identificada como sem data', () {
    final legada = rota('legado');
    expect(legada.descricaoData, 'Sem data definida');
    expect(
      RouteService.selecionarRotaDoDia([legada], 'saobras@empresa.com', hoje),
      legada,
    );
  });
  test('semana tem limites de segunda a domingo, inclusive mudança de ano', () {
    final data = DateTime(2027, 1, 1);
    expect(
      rota('segunda', data: DateTime(2026, 12, 28)).naSemanaDe(data),
      isTrue,
    );
    expect(
      rota('domingo', data: DateTime(2027, 1, 3)).naSemanaDe(data),
      isTrue,
    );
    expect(
      rota('seguinte', data: DateTime(2027, 1, 4)).naSemanaDe(data),
      isFalse,
    );
    expect(
      rota('anterior', data: DateTime(2026, 12, 27)).naSemanaDe(data),
      isFalse,
    );
  });
  test('data persiste como dia civil e rejeita datas inexistentes', () {
    final value = rota('data', data: hoje);
    expect(value.toMap()['dataColeta'], '2026-10-03');
    expect(
      CollectionRouteModel.fromMap(value.toMap()).descricaoData,
      '03/10/2026',
    );
    expect(
      () => CollectionRouteModel.fromMap({
        ...value.toMap(),
        'dataColeta': '2026-02-31',
      }),
      throwsFormatException,
    );
  });
  testWidgets(
    'lista mostra apenas minhas rotas da semana e mantém consulta estável',
    (tester) async {
      final atual = DateTime.now();
      final service = FakeRoutes([
        rota('Minha rota', data: atual),
        rota('Outro motorista', email: 'centro@empresa.com', data: atual),
        rota('Semana seguinte', data: atual.add(const Duration(days: 8))),
        rota('Antiga'),
      ]);
      await tester.pumpWidget(
        MaterialApp(
          home: WeeklyRoutesScreen(
            routeService: service,
            emailAtual: () => 'saobras@empresa.com',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Minha rota'), findsOneWidget);
      expect(find.textContaining('Outro motorista'), findsNothing);
      expect(find.textContaining('Semana seguinte'), findsNothing);
      expect(find.text('Sem data definida'), findsOneWidget);
      expect(service.emailRecebido, 'saobras@empresa.com');
      expect(service.calls, 1);
    },
  );
  testWidgets('conta sem login não faz consulta de rotas', (tester) async {
    final service = FakeRoutes([]);
    await tester.pumpWidget(
      MaterialApp(
        home: WeeklyRoutesScreen(routeService: service, emailAtual: () => null),
      ),
    );
    await tester.pumpAndSettle();
    expect(service.calls, 0);
    expect(find.text('Tentar novamente'), findsOneWidget);
  });
}
