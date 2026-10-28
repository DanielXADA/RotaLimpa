import 'dart:math' as math;
import 'package:google_maps_flutter/google_maps_flutter.dart';

class BlockedCourseSection {
  BlockedCourseSection(this.name, this.reason, List<LatLng> points)
    : points = List.unmodifiable(points) {
    if (name.trim().isEmpty ||
        name.length > 100 ||
        reason.trim().isEmpty ||
        reason.length > 300 ||
        points.length < 2 ||
        points.length > 400 ||
        points.any((p) => !validAccessCoordinate(p))) {
      throw const FormatException(
        'Informe o trecho inacessível, o motivo e ao menos dois pontos válidos.',
      );
    }
  }
  final String name, reason;
  final List<LatLng> points;
  Map<String, dynamic> toMap() => {
    'nome': name,
    'motivo': reason,
    'pontos': points.map(accessCoordinate).toList(),
  };
  factory BlockedCourseSection.fromMap(Map m) => BlockedCourseSection(
    m['nome'] as String,
    m['motivo'] as String,
    decodeAccessPoints(m['pontos']),
  );
}

class AlternativePickupPoint {
  const AlternativePickupPoint({
    required this.id,
    required this.name,
    required this.instructions,
    required this.position,
    required this.accessConfirmed,
  });
  final String id, name, instructions;
  final LatLng position;
  final bool accessConfirmed;
  void validate() {
    if (id.isEmpty ||
        id.length > 128 ||
        name.trim().isEmpty ||
        name.length > 100 ||
        instructions.trim().isEmpty ||
        instructions.length > 300 ||
        !validAccessCoordinate(position)) {
      throw const FormatException(
        'Informe nome, orientação e posição válidos para o ponto alternativo.',
      );
    }
    if (!accessConfirmed) {
      throw const FormatException(
        'Confira o acesso do caminhão e o caminho a pé antes de usar o ponto alternativo.',
      );
    }
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'nome': name,
    'orientacao': instructions,
    ...accessCoordinate(position),
    'acessoConferido': accessConfirmed,
  };
  Map<String, dynamic> toProfileMap() => {
    'versao': 1,
    ...accessCoordinate(position),
    'origem': 'administracao_ponto_compartilhado',
    'tipo': 'compartilhado',
    'pontoAlternativoId': id,
    'nome': name,
    'orientacao': instructions,
    'associacao': 'aprovada',
  };
  factory AlternativePickupPoint.fromMap(Map m) => AlternativePickupPoint(
    id: m['id'] as String,
    name: m['nome'] as String,
    instructions: m['orientacao'] as String,
    position: decodeAccessPoints([m]).single,
    accessConfirmed: m['acessoConferido'] == true,
  );
}

class CourseAccessPlan {
  const CourseAccessPlan({
    this.blocked = const [],
    this.alternatives = const [],
  });
  final List<BlockedCourseSection> blocked;
  final List<AlternativePickupPoint> alternatives;
  Map<String, dynamic> toMap() => {
    if (blocked.isNotEmpty)
      'trechosInacessiveis': blocked.map((s) => s.toMap()).toList(),
    if (alternatives.isNotEmpty)
      'pontosAlternativos': alternatives.map((s) => s.toMap()).toList(),
  };
  factory CourseAccessPlan.fromMap(Map m) => CourseAccessPlan(
    blocked: (m['trechosInacessiveis'] as List? ?? [])
        .map((s) => BlockedCourseSection.fromMap(s as Map))
        .toList(),
    alternatives: (m['pontosAlternativos'] as List? ?? [])
        .map((s) => AlternativePickupPoint.fromMap(s as Map))
        .toList(),
  );
  void validateAgainst(List<LatLng> route) {
    if (blocked.length > 100 ||
        alternatives.length > 30 ||
        alternatives.map((a) => a.id).toSet().length != alternatives.length) {
      throw const FormatException(
        'Divida as marcações de acesso em etapas menores.',
      );
    }
    for (final s in blocked) {
      if (routeUsesBlockedSection(route, s.points)) {
        throw FormatException(
          'O percurso ainda utiliza ${s.name}. Ajuste o desenho antes de salvar.',
        );
      }
    }
    for (final a in alternatives) {
      a.validate();
      if (distanceToAccessLine(a.position, route) > 25) {
        throw FormatException(
          '${a.name} precisa ficar junto a um trecho atendido pelo percurso.',
        );
      }
    }
  }
}

bool validAccessCoordinate(LatLng p) =>
    p.latitude.isFinite &&
    p.longitude.isFinite &&
    p.latitude.abs() <= 90 &&
    p.longitude.abs() <= 180;
Map<String, double> accessCoordinate(LatLng p) => {
  'latitude': p.latitude,
  'longitude': p.longitude,
};
List<LatLng> decodeAccessPoints(dynamic value) {
  if (value is! List) {
    throw const FormatException('Geometria de acesso inválida.');
  }
  return value.map((m) {
    if (m is! Map || m['latitude'] is! num || m['longitude'] is! num) {
      throw const FormatException('Posição de acesso inválida.');
    }
    final lat = (m['latitude'] as num).toDouble(),
        lon = (m['longitude'] as num).toDouble();
    if (!lat.isFinite || !lon.isFinite || lat.abs() > 90 || lon.abs() > 180) {
      throw const FormatException('Posição de acesso inválida.');
    }
    return LatLng(lat, lon);
  }).toList();
}

double accessMeters(LatLng a, LatLng b) {
  const r = math.pi / 180;
  final x =
          (a.longitude - b.longitude) *
          math.cos((a.latitude + b.latitude) * r / 2),
      y = a.latitude - b.latitude;
  return math.sqrt(x * x + y * y) * r * 6371000;
}

LatLng projectAccessPoint(LatLng p, LatLng a, LatLng b) {
  final x = b.longitude - a.longitude, y = b.latitude - a.latitude;
  final scale = math.cos(a.latitude * math.pi / 180);
  final norm = x * x * scale * scale + y * y;
  final t = norm == 0
      ? 0.0
      : (((p.longitude - a.longitude) * x * scale * scale +
                    (p.latitude - a.latitude) * y) /
                norm)
            .clamp(0.0, 1.0);
  return LatLng(a.latitude + y * t, a.longitude + x * t);
}

double distanceToAccessLine(LatLng p, List<LatLng> line) {
  var d = double.infinity;
  for (var i = 1; i < line.length; i++) {
    d = math.min(
      d,
      accessMeters(p, projectAccessPoint(p, line[i - 1], line[i])),
    );
  }
  return d;
}

/// Interior overlap/crossing is blocked; touching an entrance at a junction is
/// permitted. This is draft validation, not a truck clearance calculation.
bool routeUsesBlockedSection(List<LatLng> route, List<LatLng> blocked) {
  var blockedLength = 0.0;
  for (var i = 1; i < blocked.length; i++) {
    blockedLength += accessMeters(blocked[i - 1], blocked[i]);
  }
  final entranceMargin = math.min(5.0, blockedLength * 0.1);
  bool interior(LatLng p) =>
      accessMeters(p, blocked.first) > entranceMargin &&
      accessMeters(p, blocked.last) > entranceMargin;
  for (var i = 1; i < route.length; i++) {
    final a = route[i - 1], b = route[i];
    for (var j = 1; j < blocked.length; j++) {
      final c = blocked[j - 1], d = blocked[j];
      final x = b.longitude - a.longitude,
          y = b.latitude - a.latitude,
          u = d.longitude - c.longitude,
          v = d.latitude - c.latitude;
      final determinant = x * v - y * u;
      if (determinant.abs() > 1e-15) {
        final dx = c.longitude - a.longitude, dy = c.latitude - a.latitude;
        final t = (dx * v - dy * u) / determinant,
            s = (dx * y - dy * x) / determinant;
        if (t >= 0 &&
            t <= 1 &&
            s >= 0 &&
            s <= 1 &&
            interior(LatLng(c.latitude + v * s, c.longitude + u * s))) {
          return true;
        }
      }
      // Nearby overlap needs matching direction; crossing is checked above.
      final norm = math.sqrt((x * x + y * y) * (u * u + v * v));
      if (norm == 0 || (x * u + y * v).abs() / norm < 0.9) {
        continue;
      }
      final middle = LatLng(
        (c.latitude + d.latitude) / 2,
        (c.longitude + d.longitude) / 2,
      );
      for (final q in [
        projectAccessPoint(a, c, d),
        projectAccessPoint(b, c, d),
        middle,
      ]) {
        if (interior(q) &&
            interior(projectAccessPoint(q, a, b)) &&
            accessMeters(q, projectAccessPoint(q, a, b)) < 3) {
          return true;
        }
      }
    }
  }
  return false;
}
