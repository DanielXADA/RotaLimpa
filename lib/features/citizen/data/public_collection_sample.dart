import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../domain/collection_approach.dart';

/// Contrato público estrito; nenhum dado pessoal ou vínculo privado é aceito.
class PublicCollectionSample {
  const PublicCollectionSample._(
    this.sample,
    this.updatedAt,
    this.published,
    this.status,
  );
  final CitizenTruckSample sample;
  final DateTime updatedAt;
  final bool published;
  final String status;

  /// GPS/device clocks can lead the server slightly. Availability below still
  /// waits for the reader clock; this is not permission to display future GPS.
  static const maxClockSkew = Duration(seconds: 2);
  static const fields = {
    'municipioId',
    'sessaoId',
    'passagemId',
    'ruaId',
    'revisao',
    'latitude',
    'longitude',
    'precisao',
    'observadoEm',
    'atualizadoEm',
    'status',
    'publicado',
  };
  factory PublicCollectionSample.fromMap(Map<String, dynamic> data) {
    bool validId(Object? value) =>
        value is String &&
        value.isNotEmpty &&
        value.length <= 128 &&
        !value.contains('/');
    bool number(Object? value, double min, double max) =>
        value is num && value.isFinite && value >= min && value <= max;
    if (data.keys.toSet().difference(fields).isNotEmpty ||
        !fields.every(data.containsKey) ||
        data['municipioId'] != 1501402 ||
        ![
          'sessaoId',
          'passagemId',
          'ruaId',
          'revisao',
        ].every((key) => validId(data[key])) ||
        !number(data['latitude'], -90, 90) ||
        !number(data['longitude'], -180, 180) ||
        !number(data['precisao'], 0.01, 15) ||
        data['observadoEm'] is! Timestamp ||
        data['atualizadoEm'] is! Timestamp ||
        data['publicado'] is! bool ||
        !['coletando', 'pausado', 'concluido'].contains(data['status'])) {
      throw const FormatException('Acompanhamento público inválido.');
    }
    final observed = (data['observadoEm'] as Timestamp).toDate();
    final updated = (data['atualizadoEm'] as Timestamp).toDate();
    if (observed.difference(updated) > maxClockSkew ||
        updated.difference(observed) > CollectionApproachEvaluator.freshness) {
      throw const FormatException('Horários de acompanhamento inválidos.');
    }
    return PublicCollectionSample._(
      CitizenTruckSample(
        sessionId: data['sessaoId'],
        collecting: data['status'] == 'coletando',
        location: MatchedCollectionPosition(
          position: LatLng(
            (data['latitude'] as num).toDouble(),
            (data['longitude'] as num).toDouble(),
          ),
          accuracy: (data['precisao'] as num).toDouble(),
          observedAt: observed,
          passId: data['passagemId'],
          streetId: data['ruaId'],
          revision: data['revisao'],
          confirmed: true,
        ),
      ),
      updated,
      data['publicado'],
      data['status'],
    );
  }
  bool availableAt(DateTime now) => sample.collecting && statusAvailableAt(now);
  bool statusAvailableAt(DateTime now) {
    final age = now.difference(sample.location.observedAt);
    return published &&
        !age.isNegative &&
        !updatedAt.isAfter(now) &&
        age <= CollectionApproachEvaluator.freshness;
  }
}
