import 'package:cloud_firestore/cloud_firestore.dart';

import '../data/seeds/route_seeder.dart';
import '../models/collection_route_model.dart';

class RouteService {
  final FirebaseFirestore _firestore;
  final RouteSeeder _seeder;

  RouteService({FirebaseFirestore? firestore, RouteSeeder? seeder})
      : _firestore = firestore ?? FirebaseFirestore.instance,
        _seeder = seeder ?? RouteSeeder(firestore: firestore);

  Future<CollectionRouteModel> buscarRotaPorEmail(
    String email,
  ) async {
    final emailFormatado = email.trim().toLowerCase();

    final resultado = await _firestore
        .collection('rotas')
        .where(
          'emailMotorista',
          isEqualTo: emailFormatado,
        )
        .limit(1)
        .get();

    if (resultado.docs.isNotEmpty) {
      final doc = resultado.docs.first;
      final dados = doc.data();

      return CollectionRouteModel.fromMap({
        ...dados,
        'id': dados['id'] ?? doc.id,
      });
    }

    return rotaPadrao(emailFormatado);
  }

  /// Método para semeadura manual/administrativa caso seja necessário popular o banco.
  /// Não é mais executado automaticamente a cada busca.
  Future<void> criarRotasIniciaisSeNaoExistirem() async {
    await _seeder.semearRotasIniciaisSeNecessario();
  }

  CollectionRouteModel rotaPadrao(
    String email,
  ) {
    return CollectionRouteModel(
      id: 'rota_padrao_001',
      dia: 'Rota de hoje',
      bairro: 'Centro',
      tempoEstimado: '2h30min',
      motorista: 'Motorista padrão',
      emailMotorista: email,
      veiculo: 'Caminhão padrão',
      turno: 'Manhã',
    );
  }

  Future<List<CollectionRouteModel>> listarRotasDisponiveis() async {
    final resultado = await _firestore.collection('rotas').get();

    return resultado.docs.map((doc) {
      final dados = doc.data();

      return CollectionRouteModel.fromMap({
        ...dados,
        'id': dados['id'] ?? doc.id,
      });
    }).toList();
  }
}
