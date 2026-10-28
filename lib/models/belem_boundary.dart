import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class MunicipalArea {
  final List<LatLng> outline;
  final List<List<LatLng>> holes;
  MunicipalArea(List<LatLng> outline, List<List<LatLng>> holes)
    : outline = List.unmodifiable(outline),
      holes = List.unmodifiable(holes.map((h) => List<LatLng>.unmodifiable(h)));
}

/// Malha simplificada do IBGE. Não define cobertura de coleta.
class BelemBoundary {
  static const assetPath = 'assets/maps/belem-municipio.geojson';
  static const municipalityCode = '1501402';
  static Future<BelemBoundary>? _cached;
  final List<MunicipalArea> areas;
  final LatLngBounds bounds;
  BelemBoundary._(List<MunicipalArea> areas, this.bounds)
    : areas = List.unmodifiable(areas);
  LatLng get center => LatLng(
    (bounds.southwest.latitude + bounds.northeast.latitude) / 2,
    (bounds.southwest.longitude + bounds.northeast.longitude) / 2,
  );
  bool contains(LatLng point) {
    bool inRing(List<LatLng> ring) {
      var inside = false;
      for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
        final a = ring[i], b = ring[j];
        if ((a.latitude > point.latitude) != (b.latitude > point.latitude) &&
            point.longitude <
                (b.longitude - a.longitude) *
                        (point.latitude - a.latitude) /
                        (b.latitude - a.latitude) +
                    a.longitude) {
          inside = !inside;
        }
      }
      return inside;
    }

    return areas.any((area) => inRing(area.outline) && !area.holes.any(inRing));
  }

  static Future<BelemBoundary> load() => _cached ??= _load();
  static Future<BelemBoundary> _load() async {
    try {
      return BelemBoundary.fromGeoJson(await rootBundle.loadString(assetPath));
    } catch (_) {
      _cached = null;
      rethrow;
    }
  }

  factory BelemBoundary.fromGeoJson(String source) {
    final data = jsonDecode(source);
    if (data is! Map ||
        data['type'] != 'FeatureCollection' ||
        data['features'] is! List) {
      throw const FormatException('Malha municipal inválida.');
    }
    final areas = <MunicipalArea>[];
    List<LatLng> ring(dynamic raw) {
      if (raw is! List || raw.length < 4) {
        throw const FormatException('Contorno incompleto.');
      }
      final points = raw.map((p) {
        if (p is! List || p.length < 2 || p[0] is! num || p[1] is! num) {
          throw const FormatException('Coordenada inválida.');
        }
        final lon = (p[0] as num).toDouble(), lat = (p[1] as num).toDouble();
        if (!lon.isFinite ||
            !lat.isFinite ||
            lon.abs() > 180 ||
            lat.abs() > 90) {
          throw const FormatException('Coordenada fora dos limites.');
        }
        return LatLng(lat, lon);
      }).toList();
      if (points.first != points.last) {
        throw const FormatException('Contorno aberto.');
      }
      return points;
    }

    for (final feature in data['features']) {
      if (feature is! Map ||
          feature['properties'] is! Map ||
          feature['properties']['codarea'].toString() != municipalityCode) {
        throw const FormatException('Malha de outro município.');
      }
      final g = feature['geometry'];
      if (g is! Map || !['Polygon', 'MultiPolygon'].contains(g['type'])) {
        throw const FormatException('Geometria municipal inválida.');
      }
      final raw = g['coordinates'];
      if (raw is! List) throw const FormatException('Geometria incompleta.');
      final polygons = g['type'] == 'Polygon' ? [raw] : raw;
      for (final polygon in polygons) {
        if (polygon is! List || polygon.isEmpty) {
          throw const FormatException('Polígono vazio.');
        }
        areas.add(
          MunicipalArea(
            ring(polygon.first),
            polygon.skip(1).map(ring).toList(),
          ),
        );
      }
    }
    if (areas.isEmpty) throw const FormatException('Município vazio.');
    final points = areas.expand((a) => a.outline).toList();
    final south = points.map((p) => p.latitude).reduce(math.min),
        north = points.map((p) => p.latitude).reduce(math.max),
        west = points.map((p) => p.longitude).reduce(math.min),
        east = points.map((p) => p.longitude).reduce(math.max);
    if (south == north || west == east) {
      throw const FormatException('Extensão municipal inválida.');
    }
    return BelemBoundary._(
      areas,
      LatLngBounds(
        southwest: LatLng(south, west),
        northeast: LatLng(north, east),
      ),
    );
  }
}
