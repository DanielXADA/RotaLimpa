import 'package:cloud_firestore/cloud_firestore.dart';
import 'admin_insights.dart';

enum AdminReportKind { executions, feedback }

extension AdminReportKindData on AdminReportKind {
  String get collection => this == AdminReportKind.executions
      ? 'historico_rotas'
      : 'feedback_coletas';
  String get dateField =>
      this == AdminReportKind.executions ? 'criadoEm' : 'registradoEm';
}

/// Operational dates always use Belém (UTC-3), independent of the browser zone.
DateTime belemTime(DateTime value) =>
    value.toUtc().subtract(const Duration(hours: 3));

String reportDate(DateTime? value) {
  if (value == null) return 'Não informado';
  final d = belemTime(value);
  String pad(int n) => n.toString().padLeft(2, '0');
  return '${pad(d.day)}/${pad(d.month)}/${d.year} ${pad(d.hour)}:${pad(d.minute)}';
}

DateTime? reportTimestamp(Object? value) {
  if (value is Timestamp) return value.toDate();
  if (value is! String) return null;
  final parsed = DateTime.tryParse(value);
  if (parsed == null || parsed.isUtc) return parsed;
  // Legacy GPS records store local ISO strings without an offset. Interpret
  // those as the operational zone, never the administrator's browser zone.
  return DateTime.utc(
    parsed.year,
    parsed.month,
    parsed.day,
    parsed.hour,
    parsed.minute,
    parsed.second,
    parsed.millisecond,
    parsed.microsecond,
  ).add(const Duration(hours: 3));
}

String feedbackLabel(Object? answer) => switch (answer) {
  'coletado' => 'Lixo coletado',
  'perdeu' => 'Perdeu a coleta',
  'proxima' => 'Deixou para a próxima',
  _ => 'Resposta não reconhecida',
};

Duration? executionDuration(AdminRecord record) {
  final start = reportTimestamp(record.data['inicio']);
  final end = reportTimestamp(record.data['fim']);
  if (start == null || end == null || end.isBefore(start)) return null;
  return end.difference(start);
}

String durationLabel(Duration? value) {
  if (value == null) return 'Não informado';
  return '${value.inHours}h ${value.inMinutes.remainder(60)}min';
}

/// CSV quoting AND formula neutralization are required for spreadsheet exports.
String operationalCsv(Iterable<List<Object?>> rows) =>
    '\uFEFF${rows.map((row) => row.map((value) {
      var text = value?.toString() ?? '';
      if (RegExp(r'^[\s\x00-\x20]*[=+@\-]').hasMatch(text)) text = "'$text";
      return '"${text.replaceAll('"', '""')}"';
    }).join(';')).join('\r\n')}\r\n';

List<AdminRecord> filterReportRows(
  List<AdminRecord> rows, {
  required String query,
  required AdminReportKind kind,
  String answer = 'Todas',
}) {
  final term = query.trim().toLowerCase();
  return rows.where((r) {
    if (kind == AdminReportKind.feedback &&
        answer != 'Todas' &&
        r.data['resposta'] != answer) {
      return false;
    }
    final fields = kind == AdminReportKind.executions
        ? ['rotaId', 'veiculoId']
        : ['rotaId', 'resposta'];
    final text = fields.map((f) => r.text(f, '')).join(' ').toLowerCase();
    return term.isEmpty ||
        text.contains(term) ||
        (kind == AdminReportKind.feedback &&
            feedbackLabel(r.data['resposta']).toLowerCase().contains(term));
  }).toList();
}

String exportOperationalReport(AdminReportKind kind, List<AdminRecord> rows) {
  if (kind == AdminReportKind.feedback) {
    return operationalCsv([
      ['Data da resposta (Belém UTC-3)', 'Percurso', 'Resposta declarada'],
      for (final r in rows)
        [
          reportDate(reportTimestamp(r.data['registradoEm'])),
          r.text('rotaId'),
          feedbackLabel(r.data['resposta']),
        ],
    ]);
  }
  return operationalCsv([
    [
      'Registrado em (Belém UTC-3)',
      'Percurso',
      'Veículo',
      'Início (Belém UTC-3)',
      'Fim (Belém UTC-3)',
      'Duração',
      'Pontos GPS',
    ],
    for (final r in rows)
      [
        reportDate(reportTimestamp(r.data['criadoEm'])),
        r.text('rotaId'),
        r.text('veiculoId'),
        reportDate(reportTimestamp(r.data['inicio'])),
        reportDate(reportTimestamp(r.data['fim'])),
        durationLabel(executionDuration(r)),
        r.data['totalPontos'],
      ],
  ]);
}
