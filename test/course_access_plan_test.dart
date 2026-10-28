import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:coleta_gps/models/course_access_plan.dart';
import 'package:coleta_gps/models/map_test_course.dart';
import 'package:coleta_gps/services/neighborhood_course_service.dart';

const a = LatLng(-1.45, -48.46),
    b = LatLng(-1.45, -48.459),
    c = LatLng(-1.45, -48.458);
AlternativePickupPoint alternate({bool checked = true, LatLng position = b}) =>
    AlternativePickupPoint(
      id: 'ponto-1',
      name: 'Entrada da passagem',
      instructions: 'Coloque os resíduos no ponto sinalizado na Rua Principal.',
      position: position,
      accessConfirmed: checked,
    );
void main() {
  test('blocked tail cannot remain in the saved truck course', () {
    final access = CourseAccessPlan(
      blocked: [
        BlockedCourseSection('Final da rua', 'Sem espaço para retorno', [b, c]),
      ],
    );
    expect(
      () => MapTestCourse(
        name: 'Linha',
        points: [a, b, c],
        neighbors: [],
        reviewed: false,
        accessPlan: access,
      ),
      throwsFormatException,
    );
  });
  test('route may stop at blocked entrance without entering', () {
    final access = CourseAccessPlan(
      blocked: [
        BlockedCourseSection('Final da rua', 'Sem retorno', [b, c]),
      ],
      alternatives: [alternate()],
    );
    final course = MapTestCourse(
      name: 'Linha',
      points: [a, b],
      neighbors: [],
      reviewed: false,
      accessPlan: access,
    );
    expect(course.accessPlan.alternatives.single.position, b);
  });
  test('interior crossing is rejected even with distant route endpoints', () {
    final route = [
      const LatLng(-1.4505, -48.4585),
      const LatLng(-1.4495, -48.4585),
    ];
    expect(routeUsesBlockedSection(route, [b, c]), true);
  });
  test('short blocked section is rejected but junction touch is allowed', () {
    const end = LatLng(-1.45, -48.45898);
    expect(routeUsesBlockedSection([a, c], [b, end]), true);
    expect(routeUsesBlockedSection([a, b], [b, end]), false);
    expect(
      routeUsesBlockedSection([const LatLng(-1.4501, -48.459), b], [b, end]),
      false,
    );
  });
  test('nearby parallel road remains permitted', () {
    final route = [
      const LatLng(-1.4501, -48.459),
      const LatLng(-1.4501, -48.458),
    ];
    expect(routeUsesBlockedSection(route, [b, c]), false);
  });
  test(
    'alternative requires walking and truck access confirmation and route proximity',
    () {
      expect(
        () => CourseAccessPlan(
          alternatives: [alternate(checked: false)],
        ).validateAgainst([a, b]),
        throwsFormatException,
      );
      expect(
        () => CourseAccessPlan(
          alternatives: [alternate(position: const LatLng(-1.46, -48.46))],
        ).validateAgainst([a, b]),
        throwsFormatException,
      );
    },
  );
  test(
    'old courses stay compatible and new access metadata survives saving',
    () {
      final course = MapTestCourse(
        name: 'Linha',
        points: [a, b],
        neighbors: [],
        reviewed: false,
        accessPlan: CourseAccessPlan(
          blocked: [
            BlockedCourseSection('Trecho', 'Sem retorno', [b, c]),
          ],
          alternatives: [alternate()],
        ),
      );
      final restored = MapTestCourse.fromMap(course.toMap());
      expect(restored.accessPlan.blocked.single.reason, 'Sem retorno');
      expect(
        restored.accessPlan.alternatives.single.toProfileMap()['tipo'],
        'compartilhado',
      );
      final legacy = MapTestCourse.fromMap(course.toSimulationMap());
      expect(legacy.accessPlan.alternatives, isEmpty);
      expect(course.toSimulationMap().keys.toSet(), {
        'bairro',
        'tempoEstimado',
        'pontos',
        'ruasVizinhas',
        'catalogoConferido',
        'somenteTeste',
        'liberadoOperacao',
      });
    },
  );
  test(
    'blocking removes both directions and prevents use as connector',
    () async {
      final arcs = [
        const CollectionRoadArc('ab', 1, 2, a, b, 'Rua Principal', true),
        const CollectionRoadArc('ab', 2, 1, b, a, 'Rua Principal', true),
        const CollectionRoadArc('bc', 2, 3, b, c, 'Passagem', false),
        const CollectionRoadArc('bc', 3, 2, c, b, 'Passagem', false),
        const CollectionRoadArc('ca', 3, 1, c, a, 'Rua Final', true),
        const CollectionRoadArc('ca', 1, 3, a, c, 'Rua Final', true),
      ];
      final network = NeighborhoodNetwork([], arcs, []).excluding({'bc'});
      expect(network.arcs.any((a) => a.key == 'bc'), false);
      final service = NeighborhoodCourseService();
      addTearDown(service.close);
      final proposal = await service.generate(network, 1, 1);
      expect(proposal.complete, true);
      expect(proposal.steps.any((s) => s.arc.key == 'bc'), false);
    },
  );
}
