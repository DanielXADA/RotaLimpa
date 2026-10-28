import 'package:cloud_firestore/cloud_firestore.dart';

enum CollectionFeedbackAnswer {
  collected('coletado'),
  missed('perdeu'),
  nextTime('proxima');

  const CollectionFeedbackAnswer(this.value);
  final String value;
}

class CollectionFeedbackRepository {
  CollectionFeedbackRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  static Map<String, dynamic> payload({
    required String residentUid,
    required String routeId,
    required String passId,
    required String sessionId,
    required String revision,
    required CollectionFeedbackAnswer answer,
  }) {
    for (final id in [residentUid, routeId, passId, sessionId, revision]) {
      if (id.isEmpty || id.length > 256 || id.contains('/')) {
        throw const FormatException('Identificação do atendimento inválida.');
      }
    }
    return {
      'moradorUid': residentUid,
      'rotaId': routeId,
      'passagemId': passId,
      'sessaoId': sessionId,
      'revisao': revision,
      'resposta': answer.value,
      'registradoEm': FieldValue.serverTimestamp(),
    };
  }

  Future<void> save({
    required String residentUid,
    required String routeId,
    required String passId,
    required String sessionId,
    required String revision,
    required CollectionFeedbackAnswer answer,
  }) async {
    final data = payload(
      residentUid: residentUid,
      routeId: routeId,
      passId: passId,
      sessionId: sessionId,
      revision: revision,
      answer: answer,
    );
    await _firestore
        .collection('feedback_coletas')
        .doc('$residentUid:$sessionId:$passId')
        .set(data)
        .timeout(const Duration(seconds: 12));
  }
}
