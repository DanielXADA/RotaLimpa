import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/public_schedule.dart';

class PublicScheduleService {
  const PublicScheduleService();
  Stream<List<PublicSchedule>> watch({bool administrative = false}) {
    try {
      Query<Map<String, dynamic>> query = FirebaseFirestore.instance.collection(
        'cronogramas_publicos',
      );
      if (!administrative) query = query.where('publicado', isEqualTo: true);
      return query.snapshots().map((snapshot) {
        final schedules = snapshot.docs
            .where((doc) => doc.data()['arquivado'] != true)
            .map((doc) => PublicSchedule.fromMap(doc.id, doc.data()))
            .toList();
        schedules.sort((a, b) => a.bairro.compareTo(b.bairro));
        return schedules;
      });
    } catch (error) {
      return Stream.error(error);
    }
  }

  Future<void> save(PublicSchedule schedule, {String? id}) async {
    final db = FirebaseFirestore.instance;
    final ref = db.collection('cronogramas_publicos').doc(id);
    await db.runTransaction((tx) async {
      final old = id == null ? null : await tx.get(ref);
      if (id != null &&
          (old?.exists != true || old?.data()?['arquivado'] == true)) {
        throw StateError('Cronograma indisponível.');
      }
      final data = {
        ...schedule.toMap(),
        'atualizadoEm': FieldValue.serverTimestamp(),
      };
      if (id == null) {
        tx.set(ref, data);
      } else {
        tx.update(ref, data);
      }
      if (schedule.publicado || old?.data()?['publicado'] == true) {
        _audit(tx, db, ref.id, schedule.publicado ? 'publicar' : 'retirar');
      }
    });
  }

  void _audit(Transaction tx, FirebaseFirestore db, String id, String action) {
    tx.set(db.collection('auditoria_administrativa').doc(), {
      'autorUid': FirebaseAuth.instance.currentUser!.uid,
      'cadastro': 'cronogramas_publicos',
      'recursoId': id,
      'acao': action,
      'campos': ['bairro', 'diasSemana', 'periodo', 'publicado'],
      'criadoEm': FieldValue.serverTimestamp(),
    });
  }

  Future<void> create(PublicSchedule schedule) => save(schedule);
  Future<void> update(PublicSchedule schedule) =>
      save(schedule, id: schedule.id);
  Future<void> setPublished(String id, bool published) async {
    final db = FirebaseFirestore.instance;
    await db.runTransaction((tx) async {
      final ref = db.collection('cronogramas_publicos').doc(id);
      final old = await tx.get(ref);
      if (!old.exists || old.data()?['arquivado'] == true) {
        throw StateError('Cronograma indisponível.');
      }
      tx.update(ref, {
        'publicado': published,
        'atualizadoEm': FieldValue.serverTimestamp(),
      });
      _audit(tx, db, id, published ? 'publicar' : 'retirar');
    });
  }
}
