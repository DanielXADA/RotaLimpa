import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:coleta_gps/models/fleet_plan_draft.dart';
import 'package:coleta_gps/services/neighborhood_course_service.dart';

NeighborhoodNetwork network() {
  final points = List.generate(
    160,
    (i) => LatLng(-1.45 + (i ~/ 40) * .0001, -48.46 + (i % 40) * .0001),
  );
  return NeighborhoodNetwork(
    [const NeighborhoodOutline('Bairro', [], [])],
    [
      for (var i = 0; i < points.length; i++)
        CollectionRoadArc(
          'r$i',
          i,
          (i + 1) % points.length,
          points[i],
          points[(i + 1) % points.length],
          'Rua $i',
          true,
        ),
    ],
    [],
  );
}

void main() {
  test(
    'snapshot preserves exclusive coverage, stage order, transit and full geometry after JSON round trip',
    () async {
      final service = NeighborhoodCourseService();
      addTearDown(service.close);
      final proposal = await service.generateFleet(network(), 0, 0, 3);
      final saved = FleetPlanDraft.fromProposal(
        proposal,
        name: 'Área de coleta',
      );
      final manifest = jsonDecode(jsonEncode(saved.manifest)) as Map;
      final stages = jsonDecode(jsonEncode(saved.stages)) as Map;
      final served = <String>[];
      double total = 0;
      var transit = false;
      for (final sector in manifest['setores'] as List) {
        served.addAll((sector['trechosColeta'] as List).cast<String>());
        LatLng? last;
        var order = 0;
        for (final id in sector['etapasIds'] as List) {
          final data = Map<String, dynamic>.from(stages[id] as Map);
          expect(data['ordem'], ++order);
          expect(data['setor'], sector['numero']);
          expect(data['liberadoOperacao'], false);
          final course = FleetPlanDraft.readStage(data);
          if (last != null) expect(course.points.first, last);
          last = course.points.last;
          total += course.length;
          transit |= course.suggestedSections.any((s) => s['coleta'] == false);
        }
      }
      expect(saved.stages.length, greaterThan(3));
      expect(served.length, served.toSet().length);
      expect(served.toSet(), proposal.network.requiredKeys);
      expect(total, closeTo(proposal.meters, .01));
      expect(transit, true);
      expect(manifest['status'], 'Rascunho');
      expect(manifest.keys, isNot(contains('motoristaUid')));
    },
  );
  test(
    'incomplete coverage and duplicate collection cannot be persisted',
    () async {
      final service = NeighborhoodCourseService();
      addTearDown(service.close);
      final n = network();
      final route = await service.generate(n, 0, 0);
      expect(
        () => FleetPlanDraft.fromProposal(
          NeighborhoodFleetProposal(n, [route, route]),
          name: 'Dup',
        ),
        throwsFormatException,
      );
      final incomplete = NeighborhoodProposal(n, [], n.requiredKeys, false);
      expect(
        () => FleetPlanDraft.fromProposal(
          NeighborhoodFleetProposal(n, [incomplete]),
          name: 'Incomplete',
        ),
        throwsFormatException,
      );
    },
  );
  test(
    'discontinuous geometry cannot be persisted even with coverage flags set',
    () async {
      final service = NeighborhoodCourseService();
      addTearDown(service.close);
      final n = network();
      final route = await service.generate(n, 0, 0);
      final steps = route.steps.toList();
      final first = steps.removeAt(0);
      steps.insert(2, first);
      final broken = NeighborhoodProposal(n, steps, {}, true);
      expect(
        () => FleetPlanDraft.fromProposal(
          NeighborhoodFleetProposal(n, [broken]),
          name: 'Broken',
        ),
        throwsFormatException,
      );
    },
  );
}
