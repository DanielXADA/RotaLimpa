import '../../../../models/collection_route_model.dart';

/// Identity survives retries and uses the operational day in Belém (UTC-3).
class DailyExecution {
  DailyExecution({required this.route, required this.start});
  final CollectionRouteModel route;
  final DateTime start;
  String get scaleId => route.escalaId!;
  String get sessionId => '${route.id}_${start.millisecondsSinceEpoch}';
  String get day {
    final local = start.toUtc().subtract(const Duration(hours: 3));
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}';
  }

  String get id => '${route.id}_$day';
  String get lockPath => 'escalas/$scaleId/controle/execucao';
  String get path => 'execucoes_diarias/$id';
}

abstract class DailyExecutionCoordinator {
  Future<void> start(DailyExecution execution);
  Future<void> pause(DailyExecution execution);

  /// Only a confirmed server revocation (or denied access) emits false.
  Stream<bool> authorization(CollectionRouteModel route);
}
