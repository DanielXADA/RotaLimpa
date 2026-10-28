import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../domain/collection_approach.dart';
import '../domain/collection_street_matcher.dart';

/// Configuração administrativa; nunca inferida do catálogo de testes.
class OperationalCollectionLink {
  OperationalCollectionLink._(
    this.routeId,
    this.driverUid,
    this.publicId,
    this.revision,
    this.start,
    this.end,
    this.days,
    this.matcher, [
    this.lineName = 'Linha de coleta',
  ]);
  final String routeId, driverUid, publicId, revision, lineName;
  final DateTime start, end;
  final List<int> days;
  final CollectionStreetMatcher matcher;
  bool available(DateTime now) =>
      !now.isBefore(start) &&
      now.isBefore(end) &&
      days.contains(now.toUtc().subtract(const Duration(hours: 3)).weekday);
  factory OperationalCollectionLink.fromMap(Map<String, dynamic> d) {
    String id(dynamic v) {
      if (v is! String || v.isEmpty || v.length > 128 || v.contains('/')) {
        throw const FormatException('Identificação de coleta inválida.');
      }
      return v;
    }

    LatLng point(dynamic v) {
      if (v is! Map || v['latitude'] is! num || v['longitude'] is! num) {
        throw const FormatException('Coordenadas inválidas.');
      }
      final lat = (v['latitude'] as num).toDouble();
      final lon = (v['longitude'] as num).toDouble();
      if (!lat.isFinite || !lon.isFinite || lat.abs() > 90 || lon.abs() > 180) {
        throw const FormatException('Coordenadas inválidas.');
      }
      return LatLng(lat, lon);
    }

    List<LatLng> geometry(dynamic v) {
      if (v is! List || v.length < 2 || v.length > 1000) {
        throw const FormatException('Geometria de rua inválida.');
      }
      return v.map(point).toList();
    }

    if (d['habilitado'] != true ||
        d['catalogoAprovado'] != true ||
        d['somenteTeste'] != false ||
        d['validoDe'] is! Timestamp ||
        d['validoAte'] is! Timestamp ||
        d['diasSemana'] is! List ||
        d['passagens'] is! List ||
        d['ruasReferencia'] is! List) {
      throw const FormatException('Coleta ainda não aprovada para alertas.');
    }
    final revision = id(d['revisao']);
    final days = (d['diasSemana'] as List).whereType<int>().toList();
    if (days.isEmpty ||
        days.length != (d['diasSemana'] as List).length ||
        days.any((v) => v < 1 || v > 7)) {
      throw const FormatException('Dias de coleta inválidos.');
    }
    final passes = (d['passagens'] as List)
        .map(
          (v) => CollectionStreetPass(
            id: id(v['id']),
            streetId: id(v['ruaId']),
            revision: revision,
            geometry: geometry(v['pontos']),
            collecting: v['coletando'] == true,
            collectionSide: switch (v['ladoColeta']) {
              'direita' => CollectionSide.right,
              'esquerda' => CollectionSide.left,
              null || 'ambos' => CollectionSide.both,
              _ => throw const FormatException('Lado de coleta inválido.'),
            },
          ),
        )
        .toList();
    final references = (d['ruasReferencia'] as List)
        .map(
          (v) =>
              ReferenceStreet(id: id(v['id']), geometry: geometry(v['pontos'])),
        )
        .toList();
    if (passes.isEmpty ||
        passes.length > 100 ||
        references.isEmpty ||
        references.length > 200 ||
        passes.map((p) => p.id).toSet().length != passes.length ||
        passes.any((p) => !references.any((r) => r.id == p.streetId))) {
      throw const FormatException('Catálogo de ruas incompleto.');
    }
    final start = (d['validoDe'] as Timestamp).toDate();
    final end = (d['validoAte'] as Timestamp).toDate();
    if (!end.isAfter(start)) throw const FormatException('Vigência inválida.');
    final coverage = d['cobertura'];
    final sw = point(coverage['sudoeste']), ne = point(coverage['nordeste']);
    if (sw.latitude >= ne.latitude || sw.longitude >= ne.longitude) {
      throw const FormatException('Cobertura inválida.');
    }
    return OperationalCollectionLink._(
      id(d['rotaId']),
      id(d['motoristaUid']),
      id(d['publicId']),
      revision,
      start,
      end,
      List.unmodifiable(days),
      CollectionStreetMatcher(
        passes: passes,
        referenceStreets: references,
        coverage: LatLngBounds(southwest: sw, northeast: ne),
      ),
      d['linhaNome'] is String ? d['linhaNome'] as String : 'Linha de coleta',
    );
  }
}
