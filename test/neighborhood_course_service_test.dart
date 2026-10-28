import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:coleta_gps/services/neighborhood_course_service.dart';

const a = LatLng(-1.45, -48.46),
    b = LatLng(-1.45, -48.459),
    c = LatLng(-1.45, -48.458),
    d = LatLng(-1.449, -48.458);
CollectionRoadArc edge(
  String key,
  int from,
  int to,
  LatLng x,
  LatLng y, {
  bool required = true,
}) => CollectionRoadArc(key, from, to, x, y, 'Rua $key', required);
List<CollectionRoadArc> twoWay(
  String key,
  int from,
  int to,
  LatLng x,
  LatLng y,
) => [edge(key, from, to, x, y), edge(key, to, from, y, x)];
Map<String, dynamic> way(
  int id,
  List<int> nodes,
  List<LatLng> points,
  Map<String, String> tags,
) => {
  'type': 'way',
  'id': id,
  'nodes': nodes,
  'geometry': points
      .map((p) => {'lat': p.latitude, 'lon': p.longitude})
      .toList(),
  'tags': {'highway': 'residential', ...tags},
};
NeighborhoodOutline outline() => const NeighborhoodOutline('Bairro', [
  [
    LatLng(-1.46, -48.47),
    LatLng(-1.46, -48.45),
    LatLng(-1.44, -48.45),
    LatLng(-1.44, -48.47),
    LatLng(-1.46, -48.47),
  ],
], []);
void main() {
  test('covers a directed loop in order without repetitions', () async {
    final s = NeighborhoodCourseService();
    addTearDown(s.close);
    final n = NeighborhoodNetwork([], [
      edge('ab', 1, 2, a, b),
      edge('bc', 2, 3, b, c),
      edge('ca', 3, 1, c, a),
    ], []);
    final p = await s.generate(n, 1, 1);
    expect(p.complete, true);
    expect(p.repetitions, 0);
    expect(p.steps.length, 3);
    for (var i = 1; i < p.steps.length; i++) {
      expect(p.steps[i].arc.from, p.steps[i - 1].arc.to);
    }
  });
  test('dead ends require return, served edges become transfers', () async {
    final s = NeighborhoodCourseService();
    addTearDown(s.close);
    final n = NeighborhoodNetwork([], [
      ...twoWay('ab', 1, 2, a, b),
      ...twoWay('bc', 2, 3, b, c),
    ], []);
    final p = await s.generate(n, 1, 1);
    expect(p.complete, true);
    expect(p.repetitions, 2);
    expect(p.steps.where((s) => s.collecting).length, 2);
    expect(p.steps.last.collecting, false);
    final draft = p.drafts('Bairro').single;
    expect(draft.reviewed, false);
    expect(draft.toMap()['liberadoOperacao'], false);
    expect(draft.suggestedSections.any((s) => s['coleta'] == false), true);
  });
  test('disconnected streets remain uncovered and cannot export', () async {
    final s = NeighborhoodCourseService();
    addTearDown(s.close);
    final n = NeighborhoodNetwork([], [
      ...twoWay('ab', 1, 2, a, b),
      ...twoWay('cd', 3, 4, c, d),
    ], []);
    final p = await s.generate(n, 1, 1);
    expect(p.complete, false);
    expect(p.uncovered, {'cd'});
    expect(() => p.drafts('Bairro'), throwsFormatException);
  });
  test('one-way terminal cannot fabricate a return connection', () async {
    final s = NeighborhoodCourseService();
    addTearDown(s.close);
    final n = NeighborhoodNetwork([], [edge('ab', 1, 2, a, b)], []);
    final p = await s.generate(n, 1, 1);
    expect(p.uncovered, isEmpty);
    expect(p.endReached, false);
    expect(p.complete, false);
  });
  test('honors reverse one-way and excludes restricted roads', () {
    final n = NeighborhoodCourseService.parseNetwork(
      [outline()],
      [
        way(10, [1, 2], [a, b], {'oneway': '-1'}),
        way(11, [2, 3], [b, c], {'hgv': 'no'}),
        way(12, [3, 4], [c, d], {'access:conditional': 'no @ (Mo)'}),
      ],
      (_) => true,
    );
    expect(n.arcs.length, 1);
    expect(n.arcs.single.from, 2);
    expect(n.arcs.single.to, 1);
    expect(n.exclusions.length, 2);
  });
  test('neighbor street outside polygon is a connector, not collection', () {
    final small = const NeighborhoodOutline('Bairro', [
      [
        LatLng(-1.451, -48.4605),
        LatLng(-1.451, -48.4595),
        LatLng(-1.449, -48.4595),
        LatLng(-1.449, -48.4605),
        LatLng(-1.451, -48.4605),
      ],
    ], []);
    final n = NeighborhoodCourseService.parseNetwork(
      [small],
      [
        way(1, [1, 2, 3], [a, b, c], {}),
      ],
      (_) => true,
    );
    expect(n.requiredKeys, {'1:0'});
    expect(
      n.arcs.where((a) => a.key == '1:1').every((a) => !a.requiredCollection),
      true,
    );
  });
  test('assembles reversed boundary fragments and rejects open boundary', () {
    Map<String, dynamic> member(List<LatLng> pts) => {
      'type': 'way',
      'role': 'outer',
      'geometry': pts
          .map((p) => {'lat': p.latitude, 'lon': p.longitude})
          .toList(),
    };
    final boundary = NeighborhoodCourseService.parseOutline('Bairro', {
      'members': [
        member([a, b, c]),
        member([a, d, c]),
      ],
    });
    expect(boundary.rings.single.first, boundary.rings.single.last);
    expect(
      () => NeighborhoodCourseService.parseOutline('Bairro', {
        'members': [
          member([a, b, c]),
        ],
      }),
      throwsFormatException,
    );
  });
  test('missing neighborhood limits fail before road query', () async {
    var count = 0;
    final s = NeighborhoodCourseService(
      client: MockClient((r) async {
        count++;
        return http.Response(jsonEncode({'elements': []}), 200);
      }),
    );
    addTearDown(s.close);
    await expectLater(s.load(['Cremação']), throwsFormatException);
    expect(
      count,
      2,
    ); // Exact names, then case-insensitive lookup; no road query.
  });
  test('partial Overpass response is rejected', () async {
    final s = NeighborhoodCourseService(
      client: MockClient(
        (r) async => http.Response(
          jsonEncode({'elements': [], 'remark': 'timeout'}),
          200,
        ),
      ),
    );
    addTearDown(s.close);
    await expectLater(s.query('query'), throwsFormatException);
  });
  test('stage splitting preserves every meter and adjacent endpoints', () {
    final arcs = <CollectionWalkStep>[];
    for (var i = 0; i < 180; i++) {
      final x = LatLng(-1.45, -48.46 + i * .0009),
          y = LatLng(-1.45, -48.46 + (i + 1) * .0009);
      arcs.add(CollectionWalkStep(edge('$i', i, i + 1, x, y), true));
    }
    final n = NeighborhoodNetwork([], arcs.map((s) => s.arc).toList(), []);
    final p = NeighborhoodProposal(n, arcs, {}, true);
    final ds = p.drafts('Bairro');
    expect(ds.length, greaterThan(1));
    expect(ds.fold<double>(0, (s, d) => s + d.length), closeTo(p.meters, .1));
    for (var i = 1; i < ds.length; i++) {
      expect(ds[i - 1].points.last, ds[i].points.first);
    }
    for (final draft in ds) {
      expect(draft.points.length, lessThanOrEqualTo(400));
      var cursor = 0;
      for (final section in draft.suggestedSections) {
        expect(section['inicio'], cursor);
        cursor = section['fim'] as int;
      }
      expect(cursor, draft.points.length - 1);
    }
  });
  test(
    'main road scope excludes passages and service from collection, not connectivity',
    () async {
      final n = NeighborhoodCourseService.parseNetwork(
        [outline()],
        [
          way(1, [1, 2], [a, b], {'name': 'Rua Principal'}),
          way(2, [2, 3], [b, c], {'name': 'Passagem da Paz'}),
          way(3, [3, 4], [c, d], {'name': 'Travessa Final'}),
          way(4, [2, 4], [b, d], {
            'highway': 'service',
            'name': 'Acesso de serviço',
          }),
        ],
        (_) => true,
      );
      final selected = n.prioritizeMainRoads();
      expect(selected.requiredKeys, {'1:0', '3:0'});
      expect(n.requiredKeys, {'1:0', '2:0', '3:0', '4:0'});
      expect(selected.arcs.length, n.arcs.length);
      expect(selected.deferredRoads, contains('Passagem da Paz'));
      final service = NeighborhoodCourseService();
      addTearDown(service.close);
      final p = await service.generate(selected, 1, 1);
      expect(p.complete, true);
      expect(
        p.steps
            .where((s) => s.arc.key == '2:0' || s.arc.key == '4:0')
            .every((s) => !s.collecting),
        true,
      );
      expect(
        p
            .drafts('Principal')
            .expand((d) => d.suggestedSections)
            .where(
              (s) =>
                  s['nome'] == 'Passagem da Paz' ||
                  s['nome'] == 'Acesso de serviço',
            )
            .every((s) => s['coleta'] == false),
        true,
      );
    },
  );
  test('named dead end remains required in the main road mode', () {
    final n = NeighborhoodCourseService.parseNetwork(
      [outline()],
      [
        way(1, [1, 2], [a, b], {'name': 'Rua Sem Saída'}),
      ],
      (_) => true,
    ).prioritizeMainRoads();
    expect(n.requiredKeys, {'1:0'});
    expect(n.deadEndRoads, ['Rua Sem Saída']);
  });
  test('abbreviated passages are secondary but Avenida Passagem is not', () {
    final n = NeighborhoodCourseService.parseNetwork(
      [outline()],
      [
        way(1, [1, 2], [a, b], {'name': 'Psg. Nova'}),
        way(2, [2, 3], [b, c], {'name': 'Avenida Passagem'}),
      ],
      (_) => true,
    ).prioritizeMainRoads();
    expect(n.requiredKeys, {'2:0'});
  });
  test(
    'scope with no collection roads reports error instead of an empty proposal',
    () async {
      final n = NeighborhoodCourseService.parseNetwork(
        [outline()],
        [
          way(1, [1, 2], [a, b], {'name': 'Beco Novo'}),
        ],
        (_) => true,
      ).prioritizeMainRoads();
      final service = NeighborhoodCourseService();
      addTearDown(service.close);
      await expectLater(service.generate(n, 1, 1), throwsFormatException);
    },
  );
}
