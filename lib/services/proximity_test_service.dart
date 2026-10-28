import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/map_test_course.dart';

class ProximityTestService {
  final db = FirebaseFirestore.instance;
  Future<String> saveCourse(MapTestCourse course) async {
    final doc = db.collection('percursos').doc();
    await doc.set({
      ...course.toMap(),
      'criadoEm': FieldValue.serverTimestamp(),
    });
    return doc.id;
  }

  Future<String> prepare(
    String courseId,
    MapTestCourse course,
    String email,
  ) async {
    if (!course.reviewed) {
      throw StateError(
        'Confira o trajeto e todas as ruas vizinhas antes do teste.',
      );
    }
    final users = await db
        .collection('usuarios')
        .where('email', isEqualTo: email.trim().toLowerCase())
        .get();
    final citizens = users.docs
        .where(
          (d) => d.data()['tipo'] == 'morador' || d.data()['tipo'] == 'cidadao',
        )
        .toList();
    if (citizens.length != 1) {
      throw StateError(
        'Informe o e-mail de uma conta de morador já cadastrada.',
      );
    }
    final ref = db.collection('testes_proximidade').doc();
    final start = course.points.first;
    await ref.set({
      'percursoId': courseId,
      'participanteUid': citizens.single.id,
      'curso': course.toSimulationMap(),
      'sessaoId': ref.id,
      'status': 'pausado',
      'latitude': start.latitude,
      'longitude': start.longitude,
      'distancia': 0.0,
      'atualizadoEm': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  Future<void> update(
    String id,
    MapTestCourse course,
    double distance,
    String status,
    String session,
  ) {
    final point = course.positionAt(distance);
    return db.collection('testes_proximidade').doc(id).update({
      'latitude': point.latitude,
      'longitude': point.longitude,
      'distancia': distance,
      'status': status,
      'sessaoId': session,
      'atualizadoEm': FieldValue.serverTimestamp(),
    });
  }
}
