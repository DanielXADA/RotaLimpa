import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:coleta_gps/features/citizen/data/collection_feedback_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('feedback contém somente o contexto operacional e a resposta', () {
    final payload = CollectionFeedbackRepository.payload(
      residentUid: 'morador1',
      routeId: 'rota1',
      passId: 'passagem-1',
      sessionId: 'rota1_1792447551372',
      revision: 'rev1',
      answer: CollectionFeedbackAnswer.collected,
    );
    expect(payload.keys.toSet(), {
      'moradorUid',
      'rotaId',
      'passagemId',
      'sessaoId',
      'revisao',
      'resposta',
      'registradoEm',
    });
    expect(payload['resposta'], 'coletado');
    expect(payload['registradoEm'], isA<FieldValue>());
  });

  test('rejeita identificador que permita trocar o documento', () {
    expect(
      () => CollectionFeedbackRepository.payload(
        residentUid: 'morador1',
        routeId: 'rota/indevida',
        passId: 'passagem-1',
        sessionId: 'sessao1',
        revision: 'rev1',
        answer: CollectionFeedbackAnswer.missed,
      ),
      throwsFormatException,
    );
  });
}
