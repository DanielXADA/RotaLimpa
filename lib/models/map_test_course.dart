import 'course_access_plan.dart';
import 'dart:math' as math;
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../features/citizen/domain/collection_approach.dart';
import '../features/citizen/domain/collection_street_matcher.dart';

/// Manual street catalog for a controlled test; not an operational road survey.
class MapTestCourse {
  MapTestCourse({
    required this.name,
    required List<LatLng> points,
    required List<List<LatLng>> neighbors,
    required this.reviewed,
    this.suggestedStreetNames = const [],
    this.suggestedSections = const [],
    this.accessPlan = const CourseAccessPlan(),
  }) : points = List.unmodifiable(points),
       neighbors = List.unmodifiable(
         neighbors.map((s) => List<LatLng>.unmodifiable(s)),
       ) {
    if (name.trim().isEmpty ||
        name.length > 100 ||
        points.length < 2 ||
        points.length > 400 ||
        neighbors.length > 12) {
      throw const FormatException(
        'Informe o nome e desenhe de 2 a 400 pontos.',
      );
    }
    for (final street in [points, ...neighbors]) {
      if (street.length < 2 ||
          street.length > 400 ||
          street.any(
            (p) =>
                !p.latitude.isFinite ||
                !p.longitude.isFinite ||
                p.latitude.abs() > 90 ||
                p.longitude.abs() > 180,
          )) {
        throw const FormatException(
          'Há uma rua incompleta ou posição inválida.',
        );
      }
      for (var i = 1; i < street.length; i++) {
        final distance = meters(street[i - 1], street[i]);
        if (distance < .5 || distance > 150) {
          throw const FormatException(
            'Marque pontos distintos a cada curva, com no máximo 150 m entre eles.',
          );
        }
      }
    }
    accessPlan.validateAgainst(points);
    if (length > 10000) {
      throw const FormatException('Limite de 10 km por percurso de teste.');
    }
  }
  final CourseAccessPlan accessPlan;
  final List<Map<String, dynamic>> suggestedSections;
  final List<String> suggestedStreetNames;
  final String name;
  final List<LatLng> points;
  final List<List<LatLng>> neighbors;
  final bool reviewed;
  static double meters(LatLng a, LatLng b) {
    const r = math.pi / 180;
    final x =
        (b.longitude - a.longitude) *
        r *
        math.cos((a.latitude + b.latitude) * r / 2);
    final y = (b.latitude - a.latitude) * r;
    return math.sqrt(x * x + y * y) * 6371000;
  }

  double get length {
    var total = 0.0;
    for (var i = 1; i < points.length; i++) {
      total += meters(points[i - 1], points[i]);
    }
    return total;
  }

  LatLng positionAt(double distance) {
    var rest = distance.clamp(0.0, length);
    for (var i = 1; i < points.length; i++) {
      final size = meters(points[i - 1], points[i]);
      if (rest <= size) {
        final t = rest / size;
        return LatLng(
          points[i - 1].latitude +
              (points[i].latitude - points[i - 1].latitude) * t,
          points[i - 1].longitude +
              (points[i].longitude - points[i - 1].longitude) * t,
        );
      }
      rest -= size;
    }
    return points.last;
  }

  static List<Map<String, double>> encode(List<LatLng> points) => points
      .map((p) => {'latitude': p.latitude, 'longitude': p.longitude})
      .toList();
  static List<LatLng> decode(Object? value) {
    if (value is! List) throw const FormatException('Geometria inválida.');
    return value.map((p) {
      if (p is! Map || p['latitude'] is! num || p['longitude'] is! num) {
        throw const FormatException('Ponto inválido.');
      }
      final lat = (p['latitude'] as num).toDouble(),
          lng = (p['longitude'] as num).toDouble();
      // Validate before LatLng can normalize an invalid coordinate.
      if (!lat.isFinite || !lng.isFinite || lat.abs() > 90 || lng.abs() > 180) {
        throw const FormatException('Coordenada inválida.');
      }
      return LatLng(lat, lng);
    }).toList();
  }

  Map<String, dynamic> toMap() => {
    'bairro': name.trim(),
    ...accessPlan.toMap(),
    if (suggestedSections.isNotEmpty) 'trechosSugeridos': suggestedSections,
    if (suggestedStreetNames.isNotEmpty) 'ruasSugeridas': suggestedStreetNames,
    'tempoEstimado': 'Percurso de teste',
    'pontos': encode(points),
    'ruasVizinhas': neighbors
        .map((street) => {'pontos': encode(street)})
        .toList(),
    'catalogoConferido': reviewed,
    'somenteTeste': true,
    'liberadoOperacao': false,
  };
  Map<String, dynamic> toSimulationMap() {
    final data = toMap();
    return {
      for (final key in [
        'bairro',
        'tempoEstimado',
        'pontos',
        'ruasVizinhas',
        'catalogoConferido',
        'somenteTeste',
        'liberadoOperacao',
      ])
        key: data[key],
    };
  }

  factory MapTestCourse.fromMap(Map<String, dynamic> data) => MapTestCourse(
    name: data['bairro'] as String,
    accessPlan: CourseAccessPlan.fromMap(data),
    suggestedSections: (data['trechosSugeridos'] as List? ?? [])
        .whereType<Map>()
        .map((m) => Map<String, dynamic>.from(m))
        .toList(),
    suggestedStreetNames: (data['ruasSugeridas'] as List? ?? [])
        .whereType<String>()
        .toList(),
    points: decode(data['pontos']),
    neighbors: (data['ruasVizinhas'] as List)
        .map((street) => decode(street is Map ? street['pontos'] : street))
        .toList(),
    reviewed: data['catalogoConferido'] == true,
  );
  CollectionStreetPass pass(String revision) => CollectionStreetPass(
    id: 'teste',
    streetId: 'percurso-teste',
    revision: revision,
    geometry: points,
    collecting: true,
  );
  CollectionStreetMatcher matcher(String revision) {
    final all = [...points, ...neighbors.expand((s) => s)];
    final minLat = all.map((p) => p.latitude).reduce(math.min) - .001;
    final maxLat = all.map((p) => p.latitude).reduce(math.max) + .001;
    final minLng = all.map((p) => p.longitude).reduce(math.min) - .001;
    final maxLng = all.map((p) => p.longitude).reduce(math.max) + .001;
    return CollectionStreetMatcher(
      passes: [pass(revision)],
      referenceStreets: [
        ReferenceStreet(id: 'percurso-teste', geometry: points),
        for (var i = 0; i < neighbors.length; i++)
          ReferenceStreet(id: 'vizinha-$i', geometry: neighbors[i]),
      ],
      coverage: LatLngBounds(
        southwest: LatLng(minLat, minLng),
        northeast: LatLng(maxLat, maxLng),
      ),
    );
  }
}
