import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../models/map_test_course.dart';

/// Sugestão de vias para teste; não homologa restrições de caminhões.
class RoadCourseService {
  RoadCourseService({http.Client? client}) : client = client ?? http.Client();
  final http.Client client;
  List<String> suggestedStreetNames = const [];
  List<Map<String, dynamic>> suggestedSections = const [];
  void close() => client.close();
  Future<List<LatLng>> calculate(List<LatLng> stops) async {
    if (stops.length < 2 ||
        stops.length > 25 ||
        stops.any(
          (p) =>
              !p.latitude.isFinite ||
              !p.longitude.isFinite ||
              p.latitude.abs() > 90 ||
              p.longitude.abs() > 180,
        )) {
      throw const FormatException(
        'Marque de 2 a 25 pontos de passagem válidos.',
      );
    }
    final coordinates = stops
        .map((p) => '${p.longitude},${p.latitude}')
        .join(';');
    final uri = Uri.https(
      'router.project-osrm.org',
      '/route/v1/driving/$coordinates',
      {'overview': 'full', 'geometries': 'geojson', 'steps': 'true'},
    );
    final response = await client.get(uri).timeout(const Duration(seconds: 25));
    if (response.statusCode != 200) {
      throw StateError(
        'Serviço de ruas indisponível. O desenho original foi preservado.',
      );
    }
    final points = decode(response.body);
    final data = jsonDecode(response.body) as Map;
    final legs = (data['routes'][0] as Map)['legs'];
    final names = <String>[];
    if (legs is List) {
      for (final leg in legs.whereType<Map>()) {
        final steps = leg['steps'];
        if (steps is! List) continue;
        for (final step in steps.whereType<Map>()) {
          final name = step['name'];
          if (name is String &&
              name.trim().isNotEmpty &&
              name.length <= 200 &&
              (names.isEmpty || names.last != name.trim())) {
            names.add(name.trim());
          }
        }
      }
    }
    suggestedStreetNames = List.unmodifiable(names.take(100));
    final sections = <Map<String, dynamic>>[];
    var cursor = 0;
    if (legs is List) {
      for (final leg in legs.whereType<Map>()) {
        for (final step in (leg['steps'] as List? ?? []).whereType<Map>()) {
          final coordinates = step['geometry'] is Map
              ? step['geometry']['coordinates']
              : null;
          if (coordinates is! List || coordinates.length < 2) continue;
          final last = coordinates.last;
          if (last is! List ||
              last.length < 2 ||
              last[0] is! num ||
              last[1] is! num) {
            continue;
          }
          final target = LatLng(
            (last[1] as num).toDouble(),
            (last[0] as num).toDouble(),
          );
          var end = -1;
          for (var i = cursor + 1; i < points.length; i++) {
            if (MapTestCourse.meters(points[i], target) < 2) {
              end = i;
              break;
            }
          }
          if (end < 0) continue;
          final name = step['name'];
          sections.add({
            'inicio': cursor,
            'fim': end,
            'nome': name is String && name.trim().isNotEmpty
                ? name.trim()
                : 'Rua sem nome — conferir',
          });
          cursor = end;
        }
      }
    }
    suggestedSections = cursor == points.length - 1 ? sections : const [];

    return points;
  }

  static List<LatLng> decode(String body) {
    final data = jsonDecode(body);
    if (data is! Map ||
        data['code'] != 'Ok' ||
        data['routes'] is! List ||
        (data['routes'] as List).isEmpty) {
      throw const FormatException('Não foi encontrado um caminho pelas ruas.');
    }
    final route = data['routes'][0];
    final geometry = route is Map ? route['geometry'] : null;
    if (geometry is! Map ||
        geometry['type'] != 'LineString' ||
        geometry['coordinates'] is! List) {
      throw const FormatException('Resposta de ruas inválida.');
    }
    final raw = geometry['coordinates'] as List;
    if (raw.length < 2 || raw.length > 10000) {
      throw const FormatException('Geometria de ruas inválida.');
    }
    final result = <LatLng>[];
    var total = 0.0;
    for (final pair in raw) {
      if (pair is! List ||
          pair.length < 2 ||
          pair[0] is! num ||
          pair[1] is! num ||
          !(pair[0] as num).isFinite ||
          !(pair[1] as num).isFinite ||
          (pair[0] as num).abs() > 180 ||
          (pair[1] as num).abs() > 90) {
        throw const FormatException('Coordenada de rua inválida.');
      }
      final p = LatLng(
        (pair[1] as num).toDouble(),
        (pair[0] as num).toDouble(),
      );
      if (result.isEmpty) {
        result.add(p);
        continue;
      }
      final previous = result.last;
      final distance = MapTestCourse.meters(previous, p);
      if (distance < .5) continue;
      total += distance;
      if (total > 10000) {
        throw const FormatException(
          'Divida a sugestão em percursos de teste de até 10 km.',
        );
      }
      final steps = (distance / 100).ceil();
      for (var i = 1; i <= steps; i++) {
        result.add(
          LatLng(
            previous.latitude + (p.latitude - previous.latitude) * i / steps,
            previous.longitude + (p.longitude - previous.longitude) * i / steps,
          ),
        );
      }
      if (result.length > 400) {
        throw const FormatException(
          'Sugestão muito detalhada. Divida o percurso em etapas menores.',
        );
      }
    }
    if (result.length < 2) {
      throw const FormatException('Percurso sem extensão.');
    }
    return result;
  }
}
