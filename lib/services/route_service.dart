import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../data/seeds/route_seeder.dart';
import '../models/collection_route_model.dart';
import '../models/schedule_definition.dart';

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

    final rotas = await listarRotasDoMotorista(emailFormatado);
    final rota = selecionarRotaDoDia(
      rotas,
      emailFormatado,
      DateTime.now(),
      uid: FirebaseAuth.instance.currentUser?.uid,
    );
    if (rota != null) return rota;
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

  CollectionRouteModel rotaPadrao(String email) {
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

  Future<List<CollectionRouteModel>> listarRotasDoMotorista(
    String email,
  ) async {
    final normalizado = email.trim().toLowerCase();
    if (normalizado.isEmpty) return [];
    final emailConectado = FirebaseAuth.instance.currentUser?.email
        ?.trim()
        .toLowerCase();
    if (emailConectado == null || emailConectado != normalizado) {
      throw StateError(
        'A consulta de rotas exige a conta do motorista conectado.',
      );
    }
    final user = FirebaseAuth.instance.currentUser!;
    final profile = await _firestore.collection('usuarios').doc(user.uid).get();
    final source = profile.data()?['fonteEscalas'];
    if (source != null && source != 'email' && source != 'uid') {
      throw StateError('Fonte da escala inválida. Peça revisão à central.');
    }
    if (source == 'uid') {
      final id = profile.data()?['escalaAtualId'];
      if (id == null || id == '') return [];
      if (id is! String || id.contains('/')) {
        throw StateError('Sua escala precisa ser revisada pela central.');
      }
      final doc = await _firestore.collection('escalas').doc(id).get();
      if (!doc.exists) throw StateError('Escala cadastrada não encontrada.');
      final scale = ScheduleDefinition.fromMap(doc.id, doc.data()!);
      if (scale.motoristaUid != user.uid) {
        throw StateError('Escala de outra conta.');
      }
      DocumentSnapshot<Map<String, dynamic>>? vehicle;
      if (scale.veiculoId.isNotEmpty) {
        vehicle = await _firestore
            .collection('veiculos')
            .doc(scale.veiculoId)
            .get();
        if (!vehicle.exists) {
          throw StateError('Veículo da escala não encontrado.');
        }
      }
      final courses = <String, NeighborhoodCourse>{};
      for (final courseId in scale.etapas.map((e) => e.percursoId).toSet()) {
        final course = await _firestore
            .collection('percursos')
            .doc(courseId)
            .get();
        if (!course.exists) {
          throw StateError('Percurso da escala não encontrado.');
        }
        courses[courseId] = NeighborhoodCourse.fromMap(
          courseId,
          course.data()!,
        );
      }
      if (FirebaseAuth.instance.currentUser?.uid != user.uid) {
        throw StateError('A conta mudou durante a consulta da escala.');
      }
      return scale.materializar(
        uid: user.uid,
        veiculo: vehicle?.data(),
        percursos: courses,
      );
    }
    final resultado = await _firestore
        .collection('rotas')
        .where('emailMotorista', isEqualTo: normalizado)
        .get();
    return resultado.docs
        .map(
          (doc) => CollectionRouteModel.fromMap({...doc.data(), 'id': doc.id}),
        )
        .where(
          (rota) => rota.pertenceAoMotorista(
            normalizado,
            uid: FirebaseAuth.instance.currentUser?.uid,
          ),
        )
        .toList();
  }

  static CollectionRouteModel? selecionarRotaDoDia(
    List<CollectionRouteModel> rotas,
    String email,
    DateTime data, {
    String? uid,
  }) {
    final candidatas = rotas
        .where(
          (rota) =>
              rota.pertenceAoMotorista(email, uid: uid) &&
              rota.disponivelEm(data),
        )
        .toList();
    candidatas.sort((a, b) {
      final prioridade = (a.dataColeta == null && !a.recorrente ? 1 : 0)
          .compareTo(b.dataColeta == null && !b.recorrente ? 1 : 0);
      if (prioridade != 0) return prioridade;
      final turno = a.ordemTurno.compareTo(b.ordemTurno);
      return turno != 0 ? turno : a.id.compareTo(b.id);
    });
    return candidatas.isEmpty ? null : candidatas.first;
  }
}
