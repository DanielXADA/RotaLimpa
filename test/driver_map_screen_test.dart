import 'package:coleta_gps/models/collection_route_model.dart';
import 'package:coleta_gps/models/driver_schedule.dart';
import 'package:coleta_gps/screens/driver_map_screen.dart';
import 'package:coleta_gps/services/route_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

CollectionRouteModel etapa(
  String id, {
  String? escala = 'dia05',
  int? ordem = 1,
  String veiculo = 'Caminhão 05',
  String email = 'motorista@empresa.com',
  String? uid,
  List<int> dias = const [2, 4, 6],
}) => CollectionRouteModel(
  id: id,
  dia: 'Coleta',
  bairro: id,
  tempoEstimado: '3h',
  motorista: 'Motorista',
  emailMotorista: email,
  motoristaUid: uid,
  veiculo: veiculo,
  turno: 'Manhã',
  escalaId: escala,
  ordemEtapa: ordem,
  diasSemana: dias,
);

class FakeRoutes extends RouteService {
  final List<CollectionRouteModel> rotas;
  FakeRoutes(this.rotas);
  @override
  Future<List<CollectionRouteModel>> listarRotasDoMotorista(
    String email,
  ) async => rotas;
}

void main() {
  final terca = DateTime(2026, 10, 6);
  test('escala reúne bairros na ordem explícita e mantém caminhão', () {
    final escalas = DriverSchedule.paraDia(
      [etapa('São Brás', ordem: 2), etapa('Canudos')],
      'motorista@empresa.com',
      terca,
    );
    expect(escalas.length, 1);
    expect(escalas.single.etapas.map((e) => e.bairro), ['Canudos', 'São Brás']);
    expect(escalas.single.veiculo, 'Caminhão 05');
    expect(escalas.single.data, terca);
  });
  test('bloqueia ordem duplicada, incompleta e caminhões incompatíveis', () {
    for (final rotas in [
      [etapa('a'), etapa('b')],
      [etapa('a'), etapa('b', ordem: 3)],
      [
        etapa('a'),
        etapa('b', ordem: 2, dias: [3]),
      ],
      [etapa('a'), etapa('b', ordem: 2, veiculo: 'Caminhão 02')],
    ]) {
      expect(
        () => DriverSchedule.paraDia(rotas, 'motorista@empresa.com', terca),
        throwsFormatException,
      );
    }
  });
  test('isola conta e dias; UID definido é prioritário', () {
    final rotas = [
      etapa('própria', uid: 'meu'),
      etapa('alheia', uid: 'outro', escala: 'outra'),
    ];
    expect(
      DriverSchedule.paraDia(
        rotas,
        'motorista@empresa.com',
        terca,
        uid: 'meu',
      ).single.etapas.single.bairro,
      'própria',
    );
    expect(
      DriverSchedule.paraDia(
        rotas,
        'motorista@empresa.com',
        DateTime(2026, 10, 4),
        uid: 'meu',
      ),
      isEmpty,
    );
  });
  test('cadastros antigos não são agrupados por veículo por suposição', () {
    final rotas = [
      etapa('a', escala: null, ordem: null),
      etapa('b', escala: null, ordem: null),
    ];
    expect(
      DriverSchedule.paraDia(rotas, 'motorista@empresa.com', terca).length,
      2,
    );
    final map = rotas.first.toMap();
    expect(map.containsKey('escalaId'), isFalse);
    expect(map.containsKey('ordemEtapa'), isFalse);
  });
  test('metadados de escala preservam identidade da sessão antiga', () {
    final antigo = etapa('São Brás', escala: null, ordem: null);
    final novo = etapa('São Brás');
    expect(novo.toAssignmentMap(), antigo.toAssignmentMap());
    expect(CollectionRouteModel.fromMap(novo.toMap()).ordemEtapa, 1);
    for (final extra in [
      {'escalaId': 'x'},
      {'ordemEtapa': 1},
      {'escalaId': '', 'ordemEtapa': 1},
      {'escalaId': 'x', 'ordemEtapa': 0},
    ]) {
      expect(
        () => CollectionRouteModel.fromMap({...antigo.toMap(), ...extra}),
        throwsFormatException,
      );
    }
  });
  testWidgets(
    'login mostra escala com caminhão e todos os bairros sem abrir GPS',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: DriverMapScreen(
            requireDevice: false,
            emailUsuario: 'motorista@empresa.com',
            agora: () => terca,
            routeService: FakeRoutes([
              etapa('São Brás', ordem: 2),
              etapa('Canudos'),
            ]),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Minha escala'), findsOneWidget);
      expect(find.text('Caminhão 05'), findsOneWidget);
      expect(find.text('Canudos'), findsOneWidget);
      expect(find.text('São Brás'), findsOneWidget);
      expect(find.text('Ordem de atendimento'), findsOneWidget);
    },
  );
  testWidgets('dia sem coleta oferece semana sem rota demonstrativa', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: DriverMapScreen(
          requireDevice: false,
          emailUsuario: 'motorista@empresa.com',
          agora: () => DateTime(2026, 10, 4),
          routeService: FakeRoutes([etapa('São Brás')]),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Nenhuma escala atribuída para hoje'), findsOneWidget);
    expect(find.text('Ver escala da semana'), findsOneWidget);
  });
}
