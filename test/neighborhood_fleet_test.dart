import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:coleta_gps/services/neighborhood_course_service.dart';

NeighborhoodNetwork loop({int sections = 12}) {
  final points = List.generate(
    sections,
    (i) => LatLng(-1.45 + (i ~/ 4) * .0002, -48.46 + (i % 4) * .0002),
  );
  return NeighborhoodNetwork([], [
    for (var i = 0; i < sections; i++)
      CollectionRoadArc(
        'road-$i',
        i,
        (i + 1) % sections,
        points[i],
        points[(i + 1) % sections],
        'Rua $i',
        true,
      ),
  ], []);
}

void verifyFleet(NeighborhoodFleetProposal result, int count) {
  expect(result.complete, true);
  expect(result.routes, hasLength(count));
  expect(result.duplicateCollectionKeys, isEmpty);
  expect(result.uncovered, isEmpty);
  final served = [
    for (final route in result.routes)
      for (final step in route.steps)
        if (step.collecting) step.arc.key,
  ];
  expect(served.toSet(), result.network.requiredKeys);
  expect(served.length, result.network.requiredKeys.length);
  for (final route in result.routes) {
    expect(route.steps.first.arc.from, 0);
    expect(route.steps.last.arc.to, 0);
    for (var i = 1; i < route.steps.length; i++) {
      expect(route.steps[i - 1].arc.to, route.steps[i].arc.from);
    }
    for (final step in route.steps.where((s) => s.collecting)) {
      expect(route.network.requiredKeys, contains(step.arc.key));
    }
  }
}

void main() {
  test(
    'spatial candidates include return distance and cannot worsen longest journey',
    () async {
      final service = NeighborhoodCourseService();
      addTearDown(service.close);
      const width = 5, height = 4;
      final points = List.generate(
        width * height,
        (i) =>
            LatLng(-1.45 + (i ~/ width) * .0003, -48.46 + (i % width) * .0003),
      );
      final arcs = <CollectionRoadArc>[];
      for (var i = 0; i < points.length; i++) {
        for (final j in [
          if (i % width < width - 1) i + 1,
          if (i ~/ width < height - 1) i + width,
        ]) {
          arcs.add(
            CollectionRoadArc('$i-$j', i, j, points[i], points[j], 'Rua', true),
          );
          arcs.add(
            CollectionRoadArc('$i-$j', j, i, points[j], points[i], 'Rua', true),
          );
        }
      }
      final network = NeighborhoodNetwork([], arcs, []);
      final baseline = await service.generateFleet(
        network,
        0,
        0,
        3,
        compareSpatialAlternatives: false,
      );
      final result = await service.generateFleet(network, 0, 0, 3);
      verifyFleet(result, 3);
      expect(result.alternativesCompared, 3);
      expect(baseline.alternativesCompared, 1);
      expect(
        result.longestMeters,
        lessThanOrEqualTo(baseline.longestMeters + .01),
      );
      expect(
        result.baselineLongestMeters,
        closeTo(baseline.longestMeters, .001),
      );
      if ((result.longestMeters - baseline.longestMeters).abs() <= .01) {
        expect(result.meters, lessThanOrEqualTo(baseline.meters + .01));
      }
      expect(result.strategy, isNotEmpty);
      final distanceFirst = await service.generateFleet(
        network,
        0,
        0,
        3,
        objective: FleetPlanningObjective.reduceFleetDistance,
      );
      verifyFleet(distanceFirst, 3);
      expect(
        distanceFirst.objective,
        FleetPlanningObjective.reduceFleetDistance,
      );
      expect(distanceFirst.meters, lessThanOrEqualTo(baseline.meters + .01));
      if ((distanceFirst.meters - baseline.meters).abs() <= .01) {
        expect(
          distanceFirst.longestMeters,
          lessThanOrEqualTo(baseline.longestMeters + .01),
        );
      }
    },
  );
  test(
    'two and three trucks redistribute full coverage without duplicate collection',
    () async {
      final service = NeighborhoodCourseService();
      addTearDown(service.close);
      final network = loop();
      verifyFleet(await service.generateFleet(network, 0, 0, 2), 2);
      verifyFleet(await service.generateFleet(network, 0, 0, 3), 3);
      expect(
        network.requiredKeys,
        hasLength(12),
      ); // Original template stays reusable.
    },
  );
  test('shared one-way connections remain transit for other trucks', () async {
    final service = NeighborhoodCourseService();
    addTearDown(service.close);
    final result = await service.generateFleet(loop(), 0, 0, 3);
    verifyFleet(result, 3);
    expect(result.transferMeters, greaterThan(0));
    for (final route in result.routes) {
      expect(route.steps.where((s) => !s.collecting), isNotEmpty);
      final drafts = route.drafts('Veículo');
      expect(
        drafts
            .expand((d) => d.suggestedSections)
            .where((s) => s['coleta'] == false),
        isNotEmpty,
      );
    }
  });
  test(
    'equal contiguous sections are divided evenly by collection distance',
    () async {
      final service = NeighborhoodCourseService();
      addTearDown(service.close);
      final points = List.generate(6, (i) => LatLng(-1.45, -48.46 + i * .0002));
      final network = NeighborhoodNetwork([], [
        for (var i = 0; i < 5; i++) ...[
          CollectionRoadArc(
            '$i',
            i,
            i + 1,
            points[i],
            points[i + 1],
            'Rua',
            true,
          ),
          CollectionRoadArc(
            '$i',
            i + 1,
            i,
            points[i + 1],
            points[i],
            'Rua',
            true,
          ),
        ],
      ], []);
      final result = await service.generateFleet(network, 0, 0, 2);
      verifyFleet(result, 2);
      final sizes =
          result.routes.map((r) => r.network.requiredKeys.length).toList()
            ..sort();
      expect(sizes, [2, 3]);
    },
  );
  test('one truck preserves original proposal behavior', () async {
    final service = NeighborhoodCourseService();
    addTearDown(service.close);
    final network = loop();
    final single = await service.generate(network, 0, 0);
    final fleet = await service.generateFleet(network, 0, 0, 1);
    expect(
      fleet.routes.single.steps.map((s) => s.arc.key),
      single.steps.map((s) => s.arc.key),
    );
  });
  test(
    'disconnected or blocked required coverage cannot be distributed',
    () async {
      final service = NeighborhoodCourseService();
      addTearDown(service.close);
      final network = loop().excluding({'road-5'});
      await expectLater(
        service.generateFleet(network, 0, 0, 2),
        throwsFormatException,
      );
    },
  );
  test('truck count cannot create empty or excessive slots', () async {
    final service = NeighborhoodCourseService();
    addTearDown(service.close);
    for (final count in [0, 7]) {
      await expectLater(
        service.generateFleet(loop(), 0, 0, count),
        throwsFormatException,
      );
    }
    await expectLater(
      service.generateFleet(loop(sections: 2), 0, 0, 3),
      throwsFormatException,
    );
  });
}
