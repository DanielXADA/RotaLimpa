import 'package:cloud_firestore/cloud_firestore.dart';
import '../domain/collection_approach.dart';
import 'public_collection_sample.dart';

enum CollectionPublicationStatus { collecting, paused, completed }

/// Publicador separado: só será conectado ao GPS após aprovação da passagem.
/// Sem fila offline: posição atrasada não deve voltar como acompanhamento atual.
class ApprovedCollectionPublisher {
  ApprovedCollectionPublisher({FirebaseFirestore? firestore})
    : _firestore = firestore;
  final FirebaseFirestore? _firestore;
  static Map<String, dynamic> payload(
    CitizenTruckSample sample,
    CollectionPublicationStatus status,
    DateTime now,
  ) {
    final location = sample.location;
    if (!location.confirmed ||
        sample.collecting !=
            (status == CollectionPublicationStatus.collecting)) {
      throw const FormatException('Passagem de coleta não confirmada.');
    }
    final data = <String, dynamic>{
      'municipioId': 1501402,
      'sessaoId': sample.sessionId,
      'passagemId': location.passId,
      'ruaId': location.streetId,
      'revisao': location.revision,
      'latitude': location.position.latitude,
      'longitude': location.position.longitude,
      'precisao': location.accuracy,
      'observadoEm': Timestamp.fromDate(location.observedAt),
      'atualizadoEm': Timestamp.fromDate(now),
      'status': switch (status) {
        CollectionPublicationStatus.collecting => 'coletando',
        CollectionPublicationStatus.paused => 'pausado',
        CollectionPublicationStatus.completed => 'concluido',
      },
      'publicado': true,
    };
    // Validação compartilhada de campos, precisão e idade antes de transmitir.
    PublicCollectionSample.fromMap(data);
    return {...data, 'atualizadoEm': FieldValue.serverTimestamp()};
  }

  Future<void> publish(
    String publicId,
    CitizenTruckSample sample,
    CollectionPublicationStatus status,
  ) async {
    if (publicId.isEmpty || publicId.length > 128 || publicId.contains('/')) {
      throw const FormatException('Identificador público inválido.');
    }
    final data = payload(sample, status, DateTime.now());
    await (_firestore ?? FirebaseFirestore.instance)
        .collection('acompanhamento_publico')
        .doc(publicId)
        .set(data)
        .timeout(const Duration(seconds: 12));
  }
}
