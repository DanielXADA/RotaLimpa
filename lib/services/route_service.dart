import 'package:cloud_firestore/cloud_firestore.dart';

import '../data/seeds/route_seeder.dart';
import '../models/collection_route_model.dart';

class RouteService {
  final FirebaseFirestore? _customFirestore;
  final RouteSeeder? _customSeeder;

  RouteService({FirebaseFirestore? firestore, RouteSeeder? seeder})
      : _customFirestore = firestore,
        _customSeeder = seeder;

  FirebaseFirestore get _firestore =>
      _customFirestore ?? FirebaseFirestore.instance;
  RouteSeeder get _seeder =>
      _customSeeder ?? RouteSeeder(firestore: _firestore);

  Future<CollectionRouteModel?> buscarRotaPorEmail(
    String email, {
    bool criarRotaPadraoSeVazio = false,
  }) async {
    final emailFormatado = email.trim().toLowerCase();

    if (emailFormatado.isEmpty) return null;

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

    if (criarRotaPadraoSeVazio) {
      return rotaPadrao(emailFormatado);
    }

    return null;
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
