import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/collection_route_model.dart';
import '../../models/route_point_model.dart';

/// Utilitário isolado para semeadura inicial de rotas (Seed).
/// Deve ser executado apenas sob demanda (ex: comandos administrativos ou testes),
/// e NUNCA automaticamente a cada consulta do app.
class RouteSeeder {
  final FirebaseFirestore _firestore;

  RouteSeeder({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  static List<CollectionRouteModel> get rotasIniciais => [
        const CollectionRouteModel(
          id: 'rota_centro_001',
          dia: 'Rota de hoje',
          bairro: 'Centro',
          tempoEstimado: '2h30min',
          motorista: 'Motorista Centro',
          emailMotorista: 'centro@empresa.com',
          veiculo: 'Caminhão 01',
          turno: 'Manhã',
        ),
        const CollectionRouteModel(
          id: 'rota_cidade_nova_001',
          dia: 'Rota de hoje',
          bairro: 'Cidade Nova',
          tempoEstimado: '3h',
          motorista: 'Motorista Cidade Nova',
          emailMotorista: 'cidade@empresa.com',
          veiculo: 'Caminhão 02',
          turno: 'Manhã',
        ),
        const CollectionRouteModel(
          id: 'rota_ponta_negra_001',
          dia: 'Rota de hoje',
          bairro: 'Ponta Negra',
          tempoEstimado: '3h20min',
          motorista: 'Motorista Ponta Negra',
          emailMotorista: 'ponta@empresa.com',
          veiculo: 'Caminhão 03',
          turno: 'Tarde',
        ),
        const CollectionRouteModel(
          id: 'rota_flores_001',
          dia: 'Rota de hoje',
          bairro: 'Flores',
          tempoEstimado: '2h45min',
          motorista: 'Motorista Flores',
          emailMotorista: 'flores@empresa.com',
          veiculo: 'Caminhão 04',
          turno: 'Noite',
        ),
        const CollectionRouteModel(
          id: 'rota_sao_bras_001',
          dia: 'Rota de hoje',
          bairro: 'São Brás',
          tempoEstimado: '3h',
          motorista: 'Motorista São Brás',
          emailMotorista: 'saobras@empresa.com',
          veiculo: 'Caminhão 05',
          turno: 'Manhã',
          pontos: [
            RoutePointModel(latitude: -1.44708, longitude: -48.46895),
            RoutePointModel(latitude: -1.44820, longitude: -48.46870),
            RoutePointModel(latitude: -1.44930, longitude: -48.46810),
            RoutePointModel(latitude: -1.45191, longitude: -48.46787),
            RoutePointModel(latitude: -1.45300, longitude: -48.46720),
            RoutePointModel(latitude: -1.45630, longitude: -48.46571),
            RoutePointModel(latitude: -1.45540, longitude: -48.46630),
            RoutePointModel(latitude: -1.45420, longitude: -48.46710),
            RoutePointModel(latitude: -1.45280, longitude: -48.46800),
            RoutePointModel(latitude: -1.45150, longitude: -48.46880),
            RoutePointModel(latitude: -1.45020, longitude: -48.46930),
            RoutePointModel(latitude: -1.44890, longitude: -48.46910),
            RoutePointModel(latitude: -1.44780, longitude: -48.46890),
          ],
        ),
      ];

  /// Executa a semeadura das rotas iniciais apenas se ainda não existirem.
  Future<void> semearRotasIniciaisSeNecessario() async {
    for (final rota in rotasIniciais) {
      final docRef = _firestore.collection('rotas').doc(rota.id);
      final doc = await docRef.get();
      if (!doc.exists) {
        await docRef.set(rota.toMap());
      }
    }
  }
}
