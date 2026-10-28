import 'package:cloud_firestore/cloud_firestore.dart';

/// Evento público mínimo da execução. Não contém posição nem dados do motorista.
class CollectionExecutionEvent {
  const CollectionExecutionEvent({
    required this.sessionId,
    required this.revision,
    required this.startedAt,
    required this.updatedAt,
    required this.status,
  });

  final String sessionId;
  final String revision;
  final DateTime startedAt;
  final DateTime updatedAt;
  final String status;

  static const fields = {
    'municipioId',
    'sessaoId',
    'revisao',
    'iniciadoEm',
    'atualizadoEm',
    'status',
  };

  factory CollectionExecutionEvent.fromMap(Map<String, dynamic> data) {
    bool validId(Object? value) =>
        value is String &&
        value.isNotEmpty &&
        value.length <= 128 &&
        !value.contains('/');
    if (data.keys.toSet().difference(fields).isNotEmpty ||
        !fields.every(data.containsKey) ||
        data['municipioId'] != 1501402 ||
        !validId(data['sessaoId']) ||
        !validId(data['revisao']) ||
        data['iniciadoEm'] is! Timestamp ||
        data['atualizadoEm'] is! Timestamp ||
        !['coletando', 'pausado', 'concluido'].contains(data['status'])) {
      throw const FormatException('Execução pública inválida.');
    }
    final started = (data['iniciadoEm'] as Timestamp).toDate();
    final updated = (data['atualizadoEm'] as Timestamp).toDate();
    if (updated.isBefore(started)) {
      throw const FormatException('Horários da execução inválidos.');
    }
    return CollectionExecutionEvent(
      sessionId: data['sessaoId'],
      revision: data['revisao'],
      startedAt: started,
      updatedAt: updated,
      status: data['status'],
    );
  }

  bool activeAt(DateTime now) {
    final age = now.difference(startedAt);
    return status == 'coletando' &&
        onOperationalDay(now) &&
        !age.isNegative &&
        age <= const Duration(hours: 18) &&
        !updatedAt.isAfter(now);
  }

  bool onOperationalDay(DateTime now) {
    final a = startedAt.toUtc().subtract(const Duration(hours: 3));
    final b = now.toUtc().subtract(const Duration(hours: 3));
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  /// Fresh GPS can precede a delayed start event. An older session must never
  /// replace the current occurrence; a strictly newer one can be used as fallback.
  bool acceptsSampleSession(String candidate) {
    if (candidate == sessionId) return true;
    final marker = sessionId.lastIndexOf('_');
    if (marker < 0 || !candidate.startsWith(sessionId.substring(0, marker + 1))) {
      return false;
    }
    final stamp = RegExp(r'_(\d{13})$');
    final own = stamp.firstMatch(sessionId)?.group(1);
    final incoming = stamp.firstMatch(candidate)?.group(1);
    return own != null &&
        incoming != null &&
        int.parse(incoming) > int.parse(own);
  }

  bool completedAt(
    DateTime now, {
    required String revision,
    String? sessionId,
  }) =>
      status == 'concluido' &&
      this.revision == revision &&
      (sessionId == null || this.sessionId == sessionId) &&
      onOperationalDay(now) &&
      !updatedAt.isAfter(now);
}
