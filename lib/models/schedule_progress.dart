import 'dart:convert';
import 'collection_route_model.dart';

enum StageProgressStatus {
  notStarted,
  paused,
  waitingConfirmation,
  completed,
  partial,
  previousPending,
  needsReview,
  unavailable,
}

class StageProgress {
  final StageProgressStatus status;
  final double progress;
  final DateTime? started;
  const StageProgress(this.status, {this.progress = 0, this.started});
  bool get encerrada =>
      status == StageProgressStatus.completed ||
      status == StageProgressStatus.partial;
  String get descricao => switch (status) {
    StageProgressStatus.notStarted => 'Ainda não iniciada',
    StageProgressStatus.paused => 'Coleta salva • ${(progress * 100).round()}%',
    StageProgressStatus.waitingConfirmation =>
      'Encerramento aguardando confirmação',
    StageProgressStatus.completed => 'Concluída • 100%',
    StageProgressStatus.partial =>
      'Encerrada parcialmente • ${(progress * 100).round()}%',
    StageProgressStatus.previousPending => 'Coleta anterior pendente',
    StageProgressStatus.needsReview => 'Coleta salva precisa de revisão',
    StageProgressStatus.unavailable => 'Progresso indisponível',
  };

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static StageProgress paraEtapa(
    CollectionRouteModel rota,
    DateTime day,
    List<Map<String, dynamic>> rows,
  ) {
    final candidates = <Map<String, dynamic>>[];
    for (final row in rows.where((r) => r['routeId'] == rota.id)) {
      final raw = row['snapshot'];
      if (raw is! Map) {
        return const StageProgress(StageProgressStatus.needsReview);
      }
      final s = Map<String, dynamic>.from(raw);
      final started = DateTime.tryParse(
        s['start']?.toString() ?? '',
      )?.toLocal();
      if (started == null || s['version'] != 1) {
        return const StageProgress(StageProgressStatus.needsReview);
      }
      final current = row['active'] == true;
      if (!_sameDay(started, day)) {
        if (current &&
            s['completed'] != true &&
            started.isBefore(DateTime(day.year, day.month, day.day))) {
          return StageProgress(
            StageProgressStatus.previousPending,
            started: started,
          );
        }
        continue;
      }
      if (s['assignment'] != jsonEncode(rota.toAssignmentMap()) ||
          s['vehicle'] != rota.veiculo ||
          s['email'] != rota.emailMotorista) {
        return StageProgress(StageProgressStatus.needsReview, started: started);
      }
      candidates.add({...s, '_started': started, '_active': current});
    }
    if (candidates.isEmpty) {
      return const StageProgress(StageProgressStatus.notStarted);
    }
    candidates.sort((a, b) {
      final date = (b['_started'] as DateTime).compareTo(
        a['_started'] as DateTime,
      );
      if (date != 0) return date;
      return (b['_active'] == true ? 1 : 0).compareTo(
        a['_active'] == true ? 1 : 0,
      );
    });
    final latest = candidates.first;
    final raw = latest['progress'];
    if (raw is! num || !raw.isFinite || raw < 0 || raw > 1) {
      return const StageProgress(StageProgressStatus.needsReview);
    }
    final progress = raw.toDouble();
    final started = latest['_started'] as DateTime;
    final receipt = latest['finalization'];
    if (latest['completed'] == true) {
      if (receipt is! Map ||
          receipt['id'] is! String ||
          (receipt['id'] as String).isEmpty ||
          receipt['rotaId'] != rota.id) {
        return StageProgress(StageProgressStatus.needsReview, started: started);
      }
      return StageProgress(
        progress == 1
            ? StageProgressStatus.completed
            : StageProgressStatus.partial,
        progress: progress,
        started: started,
      );
    }
    return StageProgress(
      receipt != null
          ? StageProgressStatus.waitingConfirmation
          : StageProgressStatus.paused,
      progress: progress,
      started: started,
    );
  }
}

class ScheduleProgress {
  final List<StageProgress> etapas;
  ScheduleProgress(Iterable<StageProgress> etapas)
    : etapas = List.unmodifiable(etapas);
  int get encerradas => etapas.where((e) => e.encerrada).length;
  int get parciais =>
      etapas.where((e) => e.status == StageProgressStatus.partial).length;
  bool get indisponivel => etapas.any(
    (e) =>
        e.status == StageProgressStatus.unavailable ||
        e.status == StageProgressStatus.needsReview,
  );
  double get fracaoEncerradas =>
      etapas.isEmpty ? 0 : encerradas / etapas.length;
  String get descricao => indisponivel
      ? 'Não foi possível consultar o progresso neste aparelho'
      : '$encerradas de ${etapas.length} atendimentos encerrados';
}
