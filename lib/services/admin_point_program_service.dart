import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/point_program_overview.dart';

class PointProgramPage {
  const PointProgramPage(this.items, this.nextAfter);
  final List<PointProgramOverview> items;
  final String? nextAfter;
}

/// Fontes aprovadas pelas revisões de percurso. Não cria calendário por bairro.
class AdminPointProgramService {
  AdminPointProgramService({FirebaseFirestore? firestore})
    : db = firestore ?? FirebaseFirestore.instance;
  final FirebaseFirestore db;
  static const pageSize = 20;
  Future<PointProgramPage> load({String? after}) async {
    Query<Map<String, dynamic>> query = db
        .collection('vinculos_acompanhamento')
        .orderBy(FieldPath.documentId)
        .limit(pageSize + 1);
    if (after != null) query = query.startAfter([after]);
    final snapshot = await query.get(const GetOptions(source: Source.server));
    final docs = snapshot.docs.take(pageSize).toList();
    final scales = <String, Map<String, dynamic>?>{};
    final calendars = <String, Map<String, dynamic>?>{};
    final scaleIds = docs
        .map((d) => d.data()['escalaId'])
        .whereType<String>()
        .where((id) => id.isNotEmpty && id.length <= 128 && !id.contains('/'))
        .toSet();
    await Future.wait([
      for (final id in scaleIds)
        db
            .collection('escalas')
            .doc(id)
            .get(const GetOptions(source: Source.server))
            .then((doc) {
              scales[id] = doc.data();
            }),
      for (final doc in docs)
        db
            .collection('programacao_pontos')
            .doc(doc.id)
            .get(const GetOptions(source: Source.server))
            .then((snapshot) {
              calendars[doc.id] = snapshot.data();
            }),
    ]);
    final now = DateTime.now();
    return PointProgramPage(
      List.unmodifiable(
        docs.map(
          (doc) => PointProgramOverview.evaluate(
            doc.id,
            doc.data(),
            calendars[doc.id],
            scales[doc.data()['escalaId']],
            now,
          ),
        ),
      ),
      snapshot.docs.length > pageSize && docs.isNotEmpty ? docs.last.id : null,
    );
  }
}
