import '../models/course_access_plan.dart';
import 'dart:convert';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import '../models/map_test_course.dart';
import '../models/belem_boundary.dart';

class NeighborhoodOutline {
  const NeighborhoodOutline(this.name, this.rings, this.holes);
  final String name;
  final List<List<LatLng>> rings, holes;
  bool contains(LatLng p) =>
      rings.any((r) => inRing(p, r)) && !holes.any((r) => inRing(p, r));
  static bool inRing(LatLng p, List<LatLng> ring) {
    var inside = false;
    for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
      final a = ring[i], b = ring[j];
      if ((a.latitude > p.latitude) != (b.latitude > p.latitude) &&
          p.longitude <
              (b.longitude - a.longitude) *
                      (p.latitude - a.latitude) /
                      (b.latitude - a.latitude) +
                  a.longitude) {
        inside = !inside;
      }
    }
    return inside;
  }
}

class CollectionRoadArc {
  const CollectionRoadArc(
    this.key,
    this.from,
    this.to,
    this.a,
    this.b,
    this.name,
    this.requiredCollection, {
    this.secondaryRoad = false,
  });
  final String key, name;
  final int from, to;
  final LatLng a, b;
  final bool requiredCollection;
  final bool secondaryRoad;
  double get meters => MapTestCourse.meters(a, b);
}

class NeighborhoodNetwork {
  NeighborhoodNetwork(
    this.outlines,
    this.arcs,
    this.exclusions, {
    this.deferredRoads = const [],
  });
  final List<NeighborhoodOutline> outlines;
  final List<CollectionRoadArc> arcs;
  final List<String> exclusions;
  final List<String> deferredRoads;

  NeighborhoodNetwork prioritizeMainRoads() {
    final deferred = <String>{};
    final selected = arcs.map((a) {
      if (a.secondaryRoad && a.requiredCollection) deferred.add(a.name);
      return CollectionRoadArc(
        a.key,
        a.from,
        a.to,
        a.a,
        a.b,
        a.name,
        a.requiredCollection && !a.secondaryRoad,
        secondaryRoad: a.secondaryRoad,
      );
    }).toList();
    return NeighborhoodNetwork(
      outlines,
      selected,
      exclusions,
      deferredRoads: deferred.toList()..sort(),
    );
  }

  NeighborhoodNetwork excluding(Set<String> blockedKeys) => NeighborhoodNetwork(
    outlines,
    arcs.where((a) => !blockedKeys.contains(a.key)).toList(),
    exclusions,
    deferredRoads: deferredRoads,
  );

  List<String> get deadEndRoads {
    final neighbors = <int, Set<int>>{};
    for (final a in arcs) {
      (neighbors[a.from] ??= {}).add(a.to);
      (neighbors[a.to] ??= {}).add(a.from);
    }
    return (arcs
        .where(
          (a) =>
              a.requiredCollection &&
              (neighbors[a.from]?.length == 1 || neighbors[a.to]?.length == 1),
        )
        .map((a) => a.name)
        .toSet()
        .toList()
      ..sort());
  }

  Set<String> get requiredKeys =>
      arcs.where((a) => a.requiredCollection).map((a) => a.key).toSet();
  Map<int, LatLng> get nodes => {
    for (final a in arcs) a.from: a.a,
    for (final a in arcs) a.to: a.b,
  };
  int closestNode(LatLng p) {
    final entries = nodes.entries.toList()
      ..sort(
        (a, b) => MapTestCourse.meters(
          a.value,
          p,
        ).compareTo(MapTestCourse.meters(b.value, p)),
      );
    if (entries.isEmpty || MapTestCourse.meters(entries.first.value, p) > 500) {
      throw const FormatException(
        'Marque início e fim a até 500 m de uma rua carregada.',
      );
    }
    return entries.first.key;
  }
}

class CollectionWalkStep {
  const CollectionWalkStep(this.arc, this.collecting);
  final CollectionRoadArc arc;
  final bool collecting;
}

class NeighborhoodProposal {
  NeighborhoodProposal(
    this.network,
    this.steps,
    this.uncovered,
    this.endReached,
  );
  final NeighborhoodNetwork network;
  final List<CollectionWalkStep> steps;
  final Set<String> uncovered;
  final bool endReached;
  bool get complete => uncovered.isEmpty && endReached;
  double get meters => steps.fold(0, (s, a) => s + a.arc.meters);
  double get transferMeters =>
      steps.where((a) => !a.collecting).fold(0, (s, a) => s + a.arc.meters);
  int get repetitions {
    final seen = <String>{};
    return steps.where((s) => !seen.add(s.arc.key)).length;
  }

  /// Separate drafts, never truncate the walk to fit the existing editor.
  List<MapTestCourse> drafts(
    String name, {
    CourseAccessPlan accessPlan = const CourseAccessPlan(),
  }) {
    if (!complete) {
      throw const FormatException(
        'Há trechos sem cobertura ou o ponto final não foi alcançado. Revise a área.',
      );
    }
    final result = <MapTestCourse>[];
    var points = <LatLng>[], sections = <Map<String, dynamic>>[];
    var length = 0.0;
    void flush() {
      if (points.length < 2) return;
      final label = '$name • etapa ${result.length + 1}';
      result.add(
        MapTestCourse(
          name: label.length > 100 ? label.substring(0, 100) : label,
          accessPlan: accessPlan,
          points: points,
          neighbors: const [],
          reviewed: false,
          suggestedStreetNames: sections
              .map((s) => s['nome'] as String)
              .toSet()
              .toList(),
          suggestedSections: sections,
        ),
      );
      points = [];
      sections = [];
      length = 0;
    }

    for (final s in steps) {
      final arc = s.arc;
      final count = (arc.meters / 100).ceil();
      for (var i = 1; i <= count; i++) {
        final a = LatLng(
          arc.a.latitude + (arc.b.latitude - arc.a.latitude) * (i - 1) / count,
          arc.a.longitude +
              (arc.b.longitude - arc.a.longitude) * (i - 1) / count,
        );
        final b = LatLng(
          arc.a.latitude + (arc.b.latitude - arc.a.latitude) * i / count,
          arc.a.longitude + (arc.b.longitude - arc.a.longitude) * i / count,
        );
        final d = MapTestCourse.meters(a, b);
        if (points.length >= 350 ||
            length + d > 9000 ||
            sections.length >= 60) {
          flush();
        }
        if (points.isEmpty) points.add(a);
        final start = points.length - 1;
        points.add(b);
        length += d;
        if (sections.isNotEmpty &&
            sections.last['nome'] == arc.name &&
            sections.last['coleta'] == s.collecting) {
          sections.last['fim'] = points.length - 1;
        } else {
          sections.add({
            'inicio': start,
            'fim': points.length - 1,
            'nome': arc.name,
            'coleta': s.collecting,
          });
        }
      }
    }
    flush();
    return result;
  }
}

/// A reviewable daily distribution. Vehicle numbers are proposal slots, not
/// assignments to registered trucks or drivers.
enum FleetPlanningObjective { balanceJourneys, reduceFleetDistance }

class NeighborhoodFleetProposal {
  NeighborhoodFleetProposal(
    this.network,
    List<NeighborhoodProposal> routes, {
    this.strategy = 'ordem do percurso',
    this.alternativesCompared = 1,
    this.baselineMeters,
    this.baselineLongestMeters,
    this.objective = FleetPlanningObjective.balanceJourneys,
  }) : routes = List.unmodifiable(routes);
  final String strategy;
  final FleetPlanningObjective objective;
  final int alternativesCompared;
  final double? baselineMeters, baselineLongestMeters;
  double get longestMeters =>
      routes.fold(0, (largest, r) => r.meters > largest ? r.meters : largest);
  final NeighborhoodNetwork network;
  final List<NeighborhoodProposal> routes;
  Set<String> get duplicateCollectionKeys {
    final seen = <String>{}, duplicates = <String>{};
    for (final route in routes) {
      for (final step in route.steps.where((s) => s.collecting)) {
        if (!seen.add(step.arc.key)) duplicates.add(step.arc.key);
      }
    }
    return duplicates;
  }

  Set<String> get uncovered {
    final served = {
      for (final route in routes)
        for (final step in route.steps)
          if (step.collecting) step.arc.key,
    };
    return network.requiredKeys.difference(served);
  }

  bool get complete =>
      routes.isNotEmpty &&
      routes.every((r) => r.complete && r.network.requiredKeys.isNotEmpty) &&
      uncovered.isEmpty &&
      duplicateCollectionKeys.isEmpty;
  double get meters => routes.fold(0, (sum, r) => sum + r.meters);
  double get transferMeters =>
      routes.fold(0, (sum, r) => sum + r.transferMeters);
}

/// Prototype: shortest connections to the next unserved edge, not a proof of
/// global optimality. Turn restrictions, truck dimensions and side-specific
/// service need operational review before any real assignment.
class NeighborhoodCourseService {
  NeighborhoodCourseService({
    http.Client? client,
    this.host = 'overpass-api.de',
  }) : client = client ?? http.Client() {
    if (!supportedHosts.contains(host)) {
      throw ArgumentError('Fonte de ruas não reconhecida.');
    }
  }
  static const supportedHosts = ['overpass-api.de', 'overpass.private.coffee'];
  final String host;
  final _cache = <String, ({DateTime loaded, List<dynamic> elements})>{};
  DateTime? retryAfter;
  DateTime? mapUpdatedAt;
  final http.Client client;
  void close() => client.close();
  static String normalize(String s) {
    var n = s.trim().toLowerCase();
    const a = 'áàâãäéèêëíìîïóòôõöúùûüç', b = 'aaaaaeeeeiiiiooooouuuuc';
    for (var i = 0; i < a.length; i++) {
      n = n.replaceAll(a[i], b[i]);
    }
    return n;
  }

  Future<List<dynamic>> query(String q) async {
    final now = DateTime.now();
    final cached = _cache[q];
    if (cached != null &&
        now.difference(cached.loaded) < const Duration(minutes: 15)) {
      return cached.elements;
    }
    if (retryAfter != null && now.isBefore(retryAfter!)) {
      throw const FormatException(
        'A fonte de ruas pediu uma pausa. Aguarde 30 segundos antes de tentar novamente.',
      );
    }
    http.Response? response;
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        response = await client
            .post(
              Uri.https(host, '/api/interpreter'),
              headers: kIsWeb
                  ? const {}
                  : const {
                      'User-Agent': 'RotaLimpa/1.0 (neighborhood route editor)',
                    },
              body: {'data': q},
            )
            .timeout(const Duration(seconds: 60));
      } on TimeoutException {
        throw const FormatException(
          'A consulta de ruas excedeu o tempo de espera. Tente novamente ou selecione outra fonte de ruas.',
        );
      } on http.ClientException {
        throw const FormatException(
          'Não foi possível conectar à fonte de ruas. Confira a internet ou selecione outra fonte.',
        );
      }
      if (response.statusCode == 429) {
        retryAfter = DateTime.now().add(const Duration(seconds: 30));
        throw const FormatException(
          'A fonte de ruas está limitando as consultas (429). Aguarde pelo menos 30 segundos.',
        );
      }
      if ([502, 503, 504].contains(response.statusCode) && attempt == 0) {
        await Future<void>.delayed(const Duration(seconds: 5));
        continue;
      }
      break;
    }
    final r = response!;
    if (r.statusCode != 200) {
      throw FormatException(
        r.statusCode == 406
            ? 'A fonte de ruas recusou a consulta (406). Selecione outra fonte e confirme a consulta novamente.'
            : 'A fonte de ruas está indisponível (HTTP ${r.statusCode}). Tente novamente mais tarde ou selecione outra fonte.',
      );
    }
    if (r.body.length > 15000000) {
      throw const FormatException(
        'Área muito extensa. Selecione menos bairros.',
      );
    }
    dynamic json;
    try {
      json = jsonDecode(r.body);
    } on FormatException {
      throw const FormatException(
        'A fonte de ruas retornou uma resposta inválida. Tente novamente mais tarde.',
      );
    }
    if (json is! Map || json['elements'] is! List || json['remark'] != null) {
      throw const FormatException(
        'A consulta não retornou a malha completa. Tente um bairro menor.',
      );
    }
    final timestamp = json['osm3s'] is Map
        ? json['osm3s']['timestamp_osm_base']
        : null;
    if (timestamp is String) mapUpdatedAt = DateTime.tryParse(timestamp);
    final elements = List<dynamic>.unmodifiable(json['elements'] as List);
    if (_cache.length >= 6) _cache.remove(_cache.keys.first);
    _cache[q] = (loaded: DateTime.now(), elements: elements);
    return elements;
  }

  Future<NeighborhoodNetwork> load(List<String> names) async {
    if (names.isEmpty ||
        names.length > 3 ||
        names.any((n) => n.trim().length < 2 || n.length > 80) ||
        names.map(normalize).toSet().length != names.length) {
      throw const FormatException(
        'Informe de um a três bairros distintos, separados por vírgula.',
      );
    }
    final exactNames = names
        .map((n) => 'rel["name"=${jsonEncode(n.trim())}](-1.8,-49,-0.8,-47.8);')
        .join();
    var boundaryData = await query(
      '[out:json][timeout:45];${names.length == 1 ? exactNames : '($exactNames);'}out geom;',
    );
    if (boundaryData.isEmpty) {
      final pattern =
          '^(${names.map((n) => RegExp.escape(n.trim())).join('|')})\$';
      boundaryData = await query(
        '[out:json][timeout:45];rel["name"~${jsonEncode(pattern)},i](-1.8,-49,-0.8,-47.8);out geom;',
      );
    }
    final outlines = <NeighborhoodOutline>[];
    for (final name in names) {
      final matches = boundaryData
          .whereType<Map>()
          .where(
            (r) =>
                normalize('${r['tags']?['name'] ?? ''}') == normalize(name) &&
                (r['tags']?['boundary'] != null ||
                    [
                      'suburb',
                      'neighbourhood',
                      'quarter',
                    ].contains(r['tags']?['place'])),
          )
          .toList();
      if (matches.length != 1) {
        throw FormatException(
          'Limite de $name ausente ou ambíguo no mapa. Não foi inventada uma área; use o editor manual enquanto o limite é cadastrado.',
        );
      }
      outlines.add(parseOutline(name, matches.single));
    }
    final coords = outlines.expand((o) => o.rings.expand((r) => r)).toList();
    double south = 90, north = -90, west = 180, east = -180;
    for (final p in coords) {
      if (p.latitude < south) south = p.latitude;
      if (p.latitude > north) north = p.latitude;
      if (p.longitude < west) west = p.longitude;
      if (p.longitude > east) east = p.longitude;
    }
    if (north - south > .15 || east - west > .15) {
      throw const FormatException(
        'Bairros muito afastados. Gere propostas separadas.',
      );
    }
    final ways = await query(
      '[out:json][timeout:45];way["highway"~"^(residential|living_street|unclassified|service|tertiary|secondary|primary|tertiary_link|secondary_link|primary_link|trunk|trunk_link|motorway|motorway_link)\$"](${south - .005},${west - .005},${north + .005},${east + .005});out geom;',
    );
    final municipality = await BelemBoundary.load();
    return parseNetwork(outlines, ways, municipality.contains);
  }

  static NeighborhoodOutline parseOutline(String name, Map relation) {
    List<List<LatLng>> rings(String role) {
      final pieces = <List<LatLng>>[];
      for (final member
          in (relation['members'] as List? ?? []).whereType<Map>()) {
        if (member['type'] != 'way' || (member['role'] ?? '') != role) continue;
        final geometry = member['geometry'];
        if (geometry is! List || geometry.length < 2) {
          throw FormatException('Limite incompleto de $name.');
        }
        pieces.add(
          geometry
              .map(
                (p) => LatLng(
                  (p['lat'] as num).toDouble(),
                  (p['lon'] as num).toDouble(),
                ),
              )
              .toList(),
        );
      }
      final result = <List<LatLng>>[];
      while (pieces.isNotEmpty) {
        final ring = pieces.removeLast();
        while (MapTestCourse.meters(ring.first, ring.last) > .1) {
          final index = pieces.indexWhere(
            (s) =>
                MapTestCourse.meters(ring.last, s.first) < .1 ||
                MapTestCourse.meters(ring.last, s.last) < .1,
          );
          if (index < 0) {
            throw FormatException(
              'Limite aberto de $name. A cobertura não pode ser calculada.',
            );
          }
          var next = pieces.removeAt(index);
          if (MapTestCourse.meters(ring.last, next.first) > .1) {
            next = next.reversed.toList();
          }
          ring.addAll(next.skip(1));
        }
        if (ring.length < 4) throw FormatException('Limite inválido de $name.');
        result.add(ring);
      }
      return result;
    }

    final outer = rings('outer'), inner = rings('inner');
    if (outer.isEmpty) {
      throw FormatException('Não há polígono de bairro para $name.');
    }
    return NeighborhoodOutline(name, outer, inner);
  }

  static NeighborhoodNetwork parseNetwork(
    List<NeighborhoodOutline> outlines,
    List<dynamic> data,
    bool Function(LatLng) municipalContains,
  ) {
    const types = {
      'residential',
      'living_street',
      'unclassified',
      'service',
      'tertiary',
      'secondary',
      'primary',
      'tertiary_link',
      'secondary_link',
      'primary_link',
      'trunk',
      'trunk_link',
      'motorway',
      'motorway_link',
    };
    const forbidden = {'no', 'private', 'agricultural', 'forestry'};
    final arcs = <CollectionRoadArc>[], exclusions = <String>{}, seen = <int>{};
    for (final way in data.whereType<Map>()) {
      if (way['type'] != 'way' ||
          way['id'] is! int ||
          !seen.add(way['id'] as int)) {
        continue;
      }
      final tags = way['tags'] as Map? ?? {};
      final geometry = way['geometry'], ids = way['nodes'];
      if (!types.contains(tags['highway'])) continue;
      if (geometry is! List ||
          ids is! List ||
          geometry.length != ids.length ||
          ids.length < 2) {
        throw const FormatException(
          'Uma rua veio sem geometria completa. Refaça a consulta.',
        );
      }
      final name = '${tags['name'] ?? 'Rua sem nome — conferir'}';
      final secondary =
          tags['highway'] == 'service' ||
          RegExp(
            r'^(passagem|passagens|pass|psg|pge|viela|beco)(?:\s|\.|$)',
          ).hasMatch(normalize(name));
      final blocked =
          [
            'access',
            'vehicle',
            'motor_vehicle',
            'motorcar',
            'hgv',
          ].any((k) => forbidden.contains(tags[k])) ||
          tags.keys.any((k) => '$k'.endsWith(':conditional')) ||
          tags['oneway'] == 'reversible' ||
          tags['oneway'] == 'alternating';
      for (var i = 1; i < ids.length; i++) {
        final a = LatLng(
          (geometry[i - 1]['lat'] as num).toDouble(),
          (geometry[i - 1]['lon'] as num).toDouble(),
        );
        final b = LatLng(
          (geometry[i]['lat'] as num).toDouble(),
          (geometry[i]['lon'] as num).toDouble(),
        );
        final middle = LatLng(
          (a.latitude + b.latitude) / 2,
          (a.longitude + b.longitude) / 2,
        );
        final inside = outlines.any((o) => o.contains(middle));
        if (blocked) {
          if (inside) {
            exclusions.add(
              '$name (via ${way['id']}): acesso ou condição a conferir',
            );
          }
          continue;
        }
        if (!municipalContains(middle) || MapTestCourse.meters(a, b) < .5) {
          continue;
        }
        final required =
            inside &&
            !{
              'motorway',
              'motorway_link',
              'trunk',
              'trunk_link',
            }.contains(tags['highway']);
        final key = '${way['id']}:${i - 1}';
        final from = ids[i - 1] as int, to = ids[i] as int;
        final oneway = tags['oneway'];
        final single =
            ['yes', '1', 'true', '-1'].contains(oneway) ||
            (oneway != 'no' &&
                (tags['junction'] == 'roundabout' ||
                    tags['highway'] == 'motorway' ||
                    tags['highway'] == 'motorway_link'));
        if (oneway != '-1') {
          arcs.add(
            CollectionRoadArc(
              key,
              from,
              to,
              a,
              b,
              name,
              required,
              secondaryRoad: secondary,
            ),
          );
        }
        if (!single || oneway == '-1') {
          arcs.add(
            CollectionRoadArc(
              key,
              to,
              from,
              b,
              a,
              name,
              required,
              secondaryRoad: secondary,
            ),
          );
        }
      }
    }
    final network = NeighborhoodNetwork(
      outlines,
      arcs,
      exclusions.toList()..sort(),
    );
    if (network.requiredKeys.isEmpty) {
      throw const FormatException(
        'Não foram encontradas ruas de coleta nessa área.',
      );
    }
    if (network.requiredKeys.length > 3000 || arcs.length > 30000) {
      throw FormatException(
        'Malha extensa (${network.requiredKeys.length} trechos e ${arcs.length} conexões). Gere um bairro por vez ou use o editor por pontos.',
      );
    }
    return network;
  }

  Future<NeighborhoodProposal> generate(
    NeighborhoodNetwork network,
    int start,
    int end,
  ) async {
    if (network.requiredKeys.isEmpty) {
      throw const FormatException(
        'Não há trechos de coleta neste modo. Desative a prioridade de ruas, travessas e avenidas para incluir as vias secundárias.',
      );
    }
    final pending = Set<String>.of(network.requiredKeys),
        steps = <CollectionWalkStep>[];
    final adjacency = <int, List<CollectionRoadArc>>{};
    for (final arc in network.arcs) {
      (adjacency[arc.from] ??= []).add(arc);
    }
    if (!network.nodes.containsKey(start) || !network.nodes.containsKey(end)) {
      throw const FormatException('Início ou fim fora da malha carregada.');
    }
    var current = start, iteration = 0;
    void append(List<CollectionRoadArc> path) {
      for (final a in path) {
        final collecting = a.requiredCollection && pending.remove(a.key);
        steps.add(CollectionWalkStep(a, collecting));
        current = a.to;
      }
    }

    while (pending.isNotEmpty) {
      final search = _search(adjacency, current, pending: pending);
      if (search.isEmpty) break;
      append(search);
      if (++iteration % 20 == 0) await Future<void>.delayed(Duration.zero);
    }
    final back = current == end
        ? <CollectionRoadArc>[]
        : _search(adjacency, current, target: end);
    final reached = current == end || back.isNotEmpty;
    append(back);
    return NeighborhoodProposal(
      network,
      steps,
      Set.unmodifiable(pending),
      reached,
    );
  }

  /// Compare balanced reference-order and geographic-sweep partitions.
  /// Each candidate is reconnected on the directed permitted graph. Selection
  /// compares full journeys by the chosen priority, with the other distance
  /// metric breaking ties. No global time/capacity optimum is claimed.
  /// Other groups' roads are transit only.
  Future<NeighborhoodFleetProposal> generateFleet(
    NeighborhoodNetwork network,
    int start,
    int end,
    int vehicleCount, {
    bool compareSpatialAlternatives = true,
    FleetPlanningObjective objective = FleetPlanningObjective.balanceJourneys,
  }) async {
    if (vehicleCount < 1 ||
        vehicleCount > 6 ||
        vehicleCount > network.requiredKeys.length) {
      throw const FormatException(
        'Escolha de 1 a 6 caminhões, sem ultrapassar a quantidade de trechos de coleta.',
      );
    }
    final reference = await generate(network, start, end);
    if (!reference.complete) {
      throw const FormatException(
        'A área tem trechos sem conexão permitida ou não permite chegar ao fim. Revise a cobertura com um caminhão antes de distribuir a frota.',
      );
    }
    if (vehicleCount == 1) {
      return NeighborhoodFleetProposal(network, [
        reference,
      ], objective: objective);
    }
    final ordered = reference.steps.where((s) => s.collecting).toList();
    final routeCache = <String, NeighborhoodProposal>{};
    Future<NeighborhoodFleetProposal> candidate(
      List<CollectionWalkStep> ordering,
      String strategy,
    ) async {
      final routes = <NeighborhoodProposal>[];
      for (final group in _fleetGroups(ordering, vehicleCount)) {
        final sorted = group.toList()..sort();
        final signature = jsonEncode(sorted);
        var route = routeCache[signature];
        if (route == null) {
          final scoped = NeighborhoodNetwork(
            network.outlines,
            [
              for (final arc in network.arcs)
                CollectionRoadArc(
                  arc.key,
                  arc.from,
                  arc.to,
                  arc.a,
                  arc.b,
                  arc.name,
                  group.contains(arc.key),
                  secondaryRoad: arc.secondaryRoad,
                ),
            ],
            network.exclusions,
            deferredRoads: network.deferredRoads,
          );
          route = await generate(scoped, start, end);
          routeCache[signature] = route;
        }
        routes.add(route);
      }
      return NeighborhoodFleetProposal(network, routes, strategy: strategy);
    }

    final baseline = await candidate(ordered, 'ordem do percurso');
    if (!baseline.complete) {
      throw const FormatException(
        'A distribuição não cobriu a área sem duplicar coleta. Nenhum percurso foi liberado; revise a malha.',
      );
    }
    var best = baseline, compared = 1;
    if (compareSpatialAlternatives) {
      for (final longitude in [true, false]) {
        final spatial = List<CollectionWalkStep>.of(ordered)
          ..sort((a, b) {
            final ac = longitude
                ? a.arc.a.longitude + a.arc.b.longitude
                : a.arc.a.latitude + a.arc.b.latitude;
            final bc = longitude
                ? b.arc.a.longitude + b.arc.b.longitude
                : b.arc.a.latitude + b.arc.b.latitude;
            final difference = ac.compareTo(bc);
            return difference != 0
                ? difference
                : a.arc.key.compareTo(b.arc.key);
          });
        final next = await candidate(
          spatial,
          longitude ? 'setores de oeste a leste' : 'setores de sul a norte',
        );
        compared++;
        if (!next.complete) continue;
        // Compare both full-journey metrics, in the administrator's chosen order.
        final balance = objective == FleetPlanningObjective.balanceJourneys;
        final primary = balance ? next.longestMeters : next.meters;
        final previous = balance ? best.longestMeters : best.meters;
        final secondary = balance ? next.meters : next.longestMeters;
        final previousSecondary = balance ? best.meters : best.longestMeters;
        if (primary < previous - .01 ||
            ((primary - previous).abs() <= .01 &&
                secondary < previousSecondary - .01)) {
          best = next;
        }
      }
    }
    return NeighborhoodFleetProposal(
      network,
      best.routes,
      strategy: best.strategy,
      alternativesCompared: compared,
      baselineMeters: baseline.meters,
      baselineLongestMeters: baseline.longestMeters,
      objective: objective,
    );
  }

  List<Set<String>> _fleetGroups(
    List<CollectionWalkStep> ordered,
    int vehicleCount,
  ) {
    final groups = <Set<String>>[];
    var cursor = 0;
    var remaining = ordered.fold<double>(0, (sum, s) => sum + s.arc.meters);
    for (var slot = 0; slot < vehicleCount; slot++) {
      final slotsLeft = vehicleCount - slot;
      final target = remaining / slotsLeft;
      final keys = <String>{};
      var work = 0.0;
      while (cursor < ordered.length) {
        final sectionsLeft = ordered.length - cursor;
        if (keys.isNotEmpty && sectionsLeft <= slotsLeft - 1) break;
        final step = ordered[cursor];
        if (keys.isNotEmpty &&
            slotsLeft > 1 &&
            (work - target).abs() <= (work + step.arc.meters - target).abs()) {
          break;
        }
        keys.add(step.arc.key);
        work += step.arc.meters;
        cursor++;
      }
      groups.add(keys);
      remaining -= work;
    }
    return groups;
  }

  List<CollectionRoadArc> _search(
    Map<int, List<CollectionRoadArc>> graph,
    int start, {
    Set<String>? pending,
    int? target,
  }) {
    final distances = <int, double>{start: 0},
        previous = <int, CollectionRoadArc>{};
    final queue = _MinQueue()..add(start, 0);
    CollectionRoadArc? candidate;
    var best = double.infinity, reached = -1;
    while (queue.items.isNotEmpty) {
      final item = queue.remove();
      if (item.cost != distances[item.node]) continue;
      if (item.cost >= best) break;
      if (target == item.node) {
        reached = item.node;
        break;
      }
      for (final arc in graph[item.node] ?? <CollectionRoadArc>[]) {
        final cost = item.cost + arc.meters;
        if (pending?.contains(arc.key) == true && cost < best) {
          candidate = arc;
          best = cost;
        }
        if (cost < (distances[arc.to] ?? double.infinity)) {
          distances[arc.to] = cost;
          previous[arc.to] = arc;
          queue.add(arc.to, cost);
        }
      }
    }
    if (target != null && reached < 0 || target == null && candidate == null) {
      return [];
    }
    var node = target ?? candidate!.from;
    final path = <CollectionRoadArc>[];
    while (node != start) {
      final a = previous[node];
      if (a == null) return [];
      path.add(a);
      node = a.from;
    }
    final result = path.reversed.toList();
    if (candidate != null) result.add(candidate);
    return result;
  }
}

class _QueueItem {
  const _QueueItem(this.node, this.cost);
  final int node;
  final double cost;
}

class _MinQueue {
  final items = <_QueueItem>[];
  void add(int node, double cost) {
    items.add(_QueueItem(node, cost));
    var i = items.length - 1;
    while (i > 0) {
      final parent = (i - 1) ~/ 2;
      if (items[parent].cost <= cost) break;
      final x = items[parent];
      items[parent] = items[i];
      items[i] = x;
      i = parent;
    }
  }

  _QueueItem remove() {
    final first = items.first, last = items.removeLast();
    if (items.isEmpty) return first;
    items[0] = last;
    var i = 0;
    while (i * 2 + 1 < items.length) {
      var c = i * 2 + 1;
      if (c + 1 < items.length && items[c + 1].cost < items[c].cost) c++;
      if (items[i].cost <= items[c].cost) break;
      final x = items[i];
      items[i] = items[c];
      items[c] = x;
      i = c;
    }
    return first;
  }
}
