import 'dart:convert';
import '../services/neighborhood_course_service.dart';
import 'course_access_plan.dart';
import 'map_test_course.dart';

/// An immutable proposal snapshot. It does not reserve or publish resources.
class FleetPlanDraft {
  FleetPlanDraft._(this.manifest, this.stages);
  final Map<String, dynamic> manifest;
  final Map<String, Map<String, dynamic>> stages;

  factory FleetPlanDraft.fromProposal(
    NeighborhoodFleetProposal proposal, {
    required String name,
    CourseAccessPlan accessPlan = const CourseAccessPlan(),
  }) {
    name = name.trim();
    if (name.isEmpty ||
        name.length > 100 ||
        !proposal.complete ||
        proposal.routes.isEmpty ||
        proposal.routes.length > 6 ||
        proposal.network.outlines.isEmpty ||
        proposal.network.outlines.length > 3 ||
        proposal.routes.any(
          (r) => r.steps
              .where((s) => s.collecting)
              .any((s) => !proposal.network.requiredKeys.contains(s.arc.key)),
        )) {
      throw const FormatException(
        'Informe um nome e gere uma cobertura completa.',
      );
    }
    final stages = <String, Map<String, dynamic>>{};
    final sectors = <Map<String, dynamic>>[];
    for (var i = 0; i < proposal.routes.length; i++) {
      final route = proposal.routes[i];
      for (var j = 1; j < route.steps.length; j++) {
        if (route.steps[j - 1].arc.to != route.steps[j].arc.from ||
            MapTestCourse.meters(
                  route.steps[j - 1].arc.b,
                  route.steps[j].arc.a,
                ) >
                .01) {
          throw const FormatException(
            'Há uma interrupção no percurso. Gere novamente a proposta.',
          );
        }
      }
      final parts = route.drafts('Veículo ${i + 1}', accessPlan: accessPlan);
      if (parts.length > 60) {
        throw const FormatException(
          'Limite de 60 etapas por veículo. Divida a área em planos menores.',
        );
      }
      final ids = <String>[];
      for (var j = 0; j < parts.length; j++) {
        final id = 'v${i + 1}_e${j + 1}';
        ids.add(id);
        stages[id] = {...parts[j].toMap(), 'setor': i + 1, 'ordem': j + 1};
      }
      sectors.add({
        'numero': i + 1,
        'etapasIds': ids,
        'trechosColeta': route.steps
            .where((s) => s.collecting)
            .map((s) => s.arc.key)
            .toList(),
        'metros': route.meters,
        'metrosDeslocamento': route.transferMeters,
      });
    }
    final manifest = <String, dynamic>{
      'nome': name,
      'versao': 1,
      'status': 'Rascunho',
      'bairros': proposal.network.outlines.map((o) => o.name).toList(),
      'objetivo': proposal.objective.name,
      'estrategia': proposal.strategy,
      'setores': sectors,
      'quantidadeEtapas': stages.length,
      'trechosObrigatorios': proposal.network.requiredKeys.toList()..sort(),
      'metros': proposal.meters,
      'metrosDeslocamento': proposal.transferMeters,
      'maiorPercursoMetros': proposal.longestMeters,
    };
    // Leave room for Firestore's encoding overhead and server metadata.
    if (stages.isEmpty ||
        stages.length > 360 ||
        utf8.encode(jsonEncode(manifest)).length > 500000 ||
        utf8.encode(jsonEncode(stages)).length > 7000000 ||
        stages.values.any((s) => utf8.encode(jsonEncode(s)).length > 500000)) {
      throw const FormatException(
        'Plano muito grande. Divida a área em planos menores.',
      );
    }
    return FleetPlanDraft._(manifest, stages);
  }

  static MapTestCourse readStage(Map<String, dynamic> data) =>
      MapTestCourse.fromMap(data);
}
