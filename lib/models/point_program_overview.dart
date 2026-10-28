import 'package:cloud_firestore/cloud_firestore.dart';
import '../features/citizen/data/operational_collection_link.dart';
import 'collection_diagnostic.dart';

enum PointProgramStatus { ready, pending, awaitingDriver, expired }

class PointProgramOverview {
  const PointProgramOverview({
    required this.id,
    required this.line,
    required this.days,
    required this.residents,
    required this.status,
    required this.reasons,
    this.validUntil,
  });
  final String id, line;
  final List<int> days;
  final int residents;
  final PointProgramStatus status;
  final List<String> reasons;
  final DateTime? validUntil;

  factory PointProgramOverview.evaluate(
    String id,
    Map<String, dynamic> link,
    Map<String, dynamic>? calendar,
    Map<String, dynamic>? scale,
    DateTime now,
  ) {
    final reasons = <String>[];
    final days =
        (link['diasSemana'] is List ? link['diasSemana'] as List : [])
            .whereType<int>()
            .where((d) => d >= 1 && d <= 7)
            .toSet()
            .toList()
          ..sort();
    final residents = CollectionDiagnostic.map(
      link['moradores'],
    ).values.where((v) => v == true).length;
    final until = link['validoAte'] is Timestamp
        ? (link['validoAte'] as Timestamp).toDate()
        : null;
    final from = link['validoDe'] is Timestamp
        ? (link['validoDe'] as Timestamp).toDate()
        : null;
    try {
      final parsed = OperationalCollectionLink.fromMap(link);
      if (parsed.routeId != id || parsed.publicId != id) {
        reasons.add('Identificação do vínculo divergente.');
      }
    } catch (_) {
      reasons.add('Catálogo sem aprovação operacional válida.');
    }
    if (calendar == null ||
        calendar['revisao'] != link['revisao'] ||
        calendar['validoAte'] != link['validoAte'] ||
        !CollectionDiagnostic.sameDays(
          calendar['diasSemana'],
          link['diasSemana'],
        )) {
      reasons.add(
        'Calendário ausente ou divergente; revise a associação no percurso.',
      );
    }
    if (residents == 0) reasons.add('Nenhum morador autorizado neste vínculo.');
    final awaitingDriver =
        scale?['modoAtribuicao'] == 'reivindicacao' &&
        scale?['status'] == 'Disponível';
    if (scale == null ||
        (!awaitingDriver && scale['status'] != 'Ativa') ||
        !CollectionDiagnostic.sameDays(
          scale['diasSemana'],
          link['diasSemana'],
        ) ||
        !(scale['rotasIds'] is List &&
            (scale['rotasIds'] as List).contains(id))) {
      reasons.add('Escala ausente, inativa ou com dias/percursos divergentes.');
    }
    if (from == null || until == null || !until.isAfter(from)) {
      reasons.add('Vigência inválida.');
    } else if (now.isBefore(from)) {
      reasons.add('Vigência ainda não iniciada.');
    }
    final expired = until != null && !until.isAfter(now);
    if (expired) {
      reasons.add('Vigência encerrada; revise antes de renovar a associação.');
    }
    if (awaitingDriver) {
      reasons.add(
        'Aguardando motorista assumir a escala; calendário e alertas dependem da escala ativa.',
      );
    }
    return PointProgramOverview(
      id: id,
      line: link['linhaNome']?.toString() ?? 'Linha de coleta',
      days: List.unmodifiable(days),
      residents: residents,
      status: expired
          ? PointProgramStatus.expired
          : reasons.isEmpty
          ? PointProgramStatus.ready
          : awaitingDriver && reasons.length == 1
          ? PointProgramStatus.awaitingDriver
          : PointProgramStatus.pending,
      reasons: List.unmodifiable(reasons),
      validUntil: until,
    );
  }
}
