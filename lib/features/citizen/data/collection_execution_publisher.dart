import 'package:cloud_firestore/cloud_firestore.dart';

class CollectionExecutionPublisher {
  CollectionExecutionPublisher({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  static void validateId(String value) {
    if (value.isEmpty || value.length > 128 || value.contains('/')) {
      throw const FormatException('Identificador de execução inválido.');
    }
  }

  Future<void> start({
    required String publicId,
    required String sessionId,
    required String revision,
  }) async {
    validateId(publicId);
    validateId(sessionId);
    validateId(revision);
    final ref = _firestore.collection('execucoes_coleta').doc(publicId);
    await _firestore
        .runTransaction((tx) async {
          final existing = await tx.get(ref);
          final old = existing.data();
          if (old?['sessaoId'] == sessionId) {
            if (old?['revisao'] != revision || old?['status'] == 'concluido') {
              throw StateError('A execução pública mudou ou já foi encerrada.');
            }
            tx.update(ref, {
              'status': 'coletando',
              'atualizadoEm': FieldValue.serverTimestamp(),
            });
            return;
          }
          tx.set(ref, {
            'municipioId': 1501402,
            'sessaoId': sessionId,
            'revisao': revision,
            'iniciadoEm': FieldValue.serverTimestamp(),
            'atualizadoEm': FieldValue.serverTimestamp(),
            'status': 'coletando',
          });
        })
        .timeout(const Duration(seconds: 12));
  }

  Future<void> pause({
    required String publicId,
    required String sessionId,
  }) async {
    await _transition(publicId, sessionId, 'pausado');
  }

  Future<void> resume({
    required String publicId,
    required String sessionId,
  }) async {
    await _transition(publicId, sessionId, 'coletando');
  }

  Future<void> finish({required String publicId, required String sessionId}) =>
      _transition(publicId, sessionId, 'concluido');

  Future<void> _transition(
    String publicId,
    String sessionId,
    String status,
  ) async {
    validateId(publicId);
    validateId(sessionId);
    final ref = _firestore.collection('execucoes_coleta').doc(publicId);
    await _firestore
        .runTransaction((tx) async {
          final snapshot = await tx.get(ref);
          if (!snapshot.exists || snapshot.data()?['sessaoId'] != sessionId) {
            throw StateError(
              'A sessão pública não corresponde à coleta atual.',
            );
          }
          if (snapshot.data()?['status'] == 'concluido') {
            if (status == 'coletando') {
              throw StateError('A coleta já foi encerrada.');
            }
            return; // A late close/pause must not reopen a completed event.
          }
          tx.update(ref, {
            'status': status,
            'atualizadoEm': FieldValue.serverTimestamp(),
          });
        })
        .timeout(const Duration(seconds: 12));
  }
}
