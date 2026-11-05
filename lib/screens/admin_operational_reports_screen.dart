import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../core/platform/admin_report_download.dart';
import '../models/admin_insights.dart';
import '../models/admin_operational_report.dart';
import '../services/admin_operational_report_service.dart';
import '../utils/app_colors.dart';
import '../widgets/admin_design.dart';
import 'admin_recorded_trip_screen.dart';

class AdminOperationalReportsScreen extends StatefulWidget {
  const AdminOperationalReportsScreen({
    super.key,
    required this.kind,
    this.firestore,
    this.load,
    this.download,
    this.now,
  });
  final AdminReportKind kind;
  final FirebaseFirestore? firestore;
  final Future<OperationalReportPage> Function(OperationalReportRequest)? load;
  final AdminReportDownload? download;
  final DateTime? now;
  @override
  State<AdminOperationalReportsScreen> createState() => _ReportsState();
}

class _ReportsState extends State<AdminOperationalReportsScreen> {
  final search = TextEditingController();
  final cursors = <DocumentSnapshot<Map<String, dynamic>>?>[null];
  late DateTime from, until;
  late Future<OperationalReportPage> result;
  late final AdminReportDownload download;
  int page = 0;
  String answer = 'Todas';
  bool get feedback => widget.kind == AdminReportKind.feedback;

  @override
  void initState() {
    super.initState();
    download = widget.download ?? createAdminReportDownload();
    final today = belemTime(widget.now ?? DateTime.now());
    until = DateTime.utc(today.year, today.month, today.day + 1, 3);
    from = until.subtract(const Duration(days: 7));
    loadPage();
  }

  void loadPage({bool reset = false}) {
    if (reset) {
      page = 0;
      cursors
        ..clear()
        ..add(null);
    }
    final request = OperationalReportRequest(
      kind: widget.kind,
      from: from,
      until: until,
      after: cursors[page],
    );
    result = widget.load != null
        ? widget.load!(request)
        : AdminOperationalReportService(
            firestore: widget.firestore,
          ).load(request);
  }

  @override
  void didUpdateWidget(covariant AdminOperationalReportsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.kind != widget.kind ||
        oldWidget.firestore != widget.firestore) {
      search.clear();
      answer = 'Todas';
      loadPage(reset: true);
    }
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> choosePeriod() async {
    final start = belemTime(from),
        end = belemTime(until.subtract(const Duration(days: 1)));
    final selected = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: DateTime(2100),
      initialDateRange: DateTimeRange(
        start: DateTime(start.year, start.month, start.day),
        end: DateTime(end.year, end.month, end.day),
      ),
      helpText: 'Período de até 93 dias',
    );
    if (selected == null || !mounted) return;
    final a = DateTime.utc(
      selected.start.year,
      selected.start.month,
      selected.start.day,
      3,
    );
    final b = DateTime.utc(
      selected.end.year,
      selected.end.month,
      selected.end.day + 1,
      3,
    );
    if (b.difference(a) > const Duration(days: 93)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Escolha um período de até 93 dias.')),
      );
      return;
    }
    setState(() {
      from = a;
      until = b;
      loadPage(reset: true);
    });
  }

  void export(List<AdminRecord> rows) {
    try {
      download.saveCsv(
        'rota-limpa-${feedback ? 'respostas' : 'coletas'}-pagina-${page + 1}.csv',
        exportOperationalReport(widget.kind, rows),
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Download solicitado: ${rows.length} registro(s) desta página.',
          ),
        ),
      );
    } catch (_) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Não foi possível iniciar o download. Tente novamente no navegador.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
    children: [
      AdminPageHeader(
        eyebrow: feedback
            ? 'Atendimento • retorno da coleta'
            : 'Operação • registros confirmados',
        title: feedback ? 'Respostas dos moradores' : 'Relatórios operacionais',
        subtitle: feedback
            ? 'Consulte as respostas enviadas pelo Rota Limpa após a passagem do caminhão.'
            : 'Consulte os recibos de encerramento transmitidos pelo GPS RL.',
        actions: [
          OutlinedButton.icon(
            onPressed: () => setState(() => loadPage(reset: true)),
            icon: const Icon(Icons.refresh),
            label: const Text('Atualizar consulta'),
          ),
        ],
      ),
      AdminSurface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: choosePeriod,
                  icon: const Icon(Icons.date_range),
                  label: const Text('Escolher período'),
                ),
                Text(
                  '${reportDate(from).split(' ').first} a ${reportDate(until.subtract(const Duration(days: 1))).split(' ').first} • Belém (UTC-3)',
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                labelText: feedback
                    ? 'Buscar percurso nesta página'
                    : 'Buscar percurso ou veículo nesta página',
                suffixIcon: IconButton(
                  tooltip: 'Limpar busca',
                  icon: const Icon(Icons.clear),
                  onPressed: () => setState(search.clear),
                ),
              ),
            ),
            if (feedback) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final item in ['Todas', 'coletado', 'perdeu', 'proxima'])
                    ChoiceChip(
                      label: Text(
                        item == 'Todas' ? 'Todas' : feedbackLabel(item),
                      ),
                      selected: answer == item,
                      onSelected: (_) => setState(() => answer = item),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 16),
      AdminNotice(
        feedback
            ? 'As respostas são declarações dos moradores, não comprovantes de coleta. A ausência de resposta não indica coleta perdida. Identidades e pontos exatos não são incluídos na exportação.'
            : 'Encerramento não comprova coleta em todos os imóveis. Os pontos GPS representam amostras transmitidas, não quantidade de lixo nem percentual coletado.',
      ),
      const SizedBox(height: 16),
      FutureBuilder<OperationalReportPage>(
        future: result,
        builder: (context, snapshot) {
          // Never render an old page while a new server query is in progress.
          if (snapshot.connectionState != ConnectionState.done) {
            return const Padding(
              padding: EdgeInsets.all(24),
              child: LinearProgressIndicator(),
            );
          }
          if (snapshot.hasError) {
            return AdminEmptyState(
              title: 'Consulta indisponível',
              icon: Icons.cloud_off_outlined,
              detail:
                  'Confira a conexão e o acesso administrativo. Nenhum resultado foi presumido.',
              action: OutlinedButton(
                onPressed: () => setState(loadPage),
                child: const Text('Tentar novamente'),
              ),
            );
          }
          final value = snapshot.data!;
          final rows = filterReportRows(
            value.rows,
            query: search.text,
            kind: widget.kind,
            answer: answer,
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AdminMetricGrid(
                children: feedback
                    ? [
                        for (final item in ['coletado', 'perdeu', 'proxima'])
                          AdminMetric(
                            label: feedbackLabel(item),
                            value:
                                '${rows.where((r) => r.data['resposta'] == item).length}',
                            detail: 'Nesta página, com os filtros atuais',
                            icon: item == 'coletado'
                                ? Icons.task_alt
                                : item == 'perdeu'
                                ? Icons.event_busy
                                : Icons.event_repeat,
                            color: item == 'perdeu'
                                ? AppColors.error
                                : AppColors.operationalGreenDark,
                          ),
                      ]
                    : [
                        AdminMetric(
                          label: 'Encerramentos',
                          value: '${rows.length}',
                          detail: 'Nesta página, com os filtros atuais',
                          icon: Icons.fact_check_outlined,
                        ),
                        AdminMetric(
                          label: 'Veículos distintos',
                          value:
                              '${rows.map((r) => r.data['veiculoId']).whereType<String>().where((s) => s.isNotEmpty).toSet().length}',
                          detail: 'Identificadores presentes nos recibos',
                          icon: Icons.local_shipping_outlined,
                        ),
                        AdminMetric(
                          label: 'Percursos distintos',
                          value:
                              '${rows.map((r) => r.data['rotaId']).whereType<String>().where((s) => s.isNotEmpty).toSet().length}',
                          detail: 'Nesta página, com os filtros atuais',
                          icon: Icons.route_outlined,
                        ),
                      ],
              ),
              const SizedBox(height: 16),
              AdminSurface(
                title:
                    'Página ${page + 1} • ${rows.length} de ${value.rows.length} registros exibidos',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: page == 0
                              ? null
                              : () => setState(() {
                                  page--;
                                  loadPage();
                                }),
                          icon: const Icon(Icons.chevron_left),
                          label: const Text('Anterior'),
                        ),
                        OutlinedButton.icon(
                          onPressed: value.next == null
                              ? null
                              : () => setState(() {
                                  if (cursors.length > page + 1) {
                                    cursors.removeRange(
                                      page + 1,
                                      cursors.length,
                                    );
                                  }
                                  cursors.add(value.next);
                                  page++;
                                  loadPage();
                                }),
                          icon: const Icon(Icons.chevron_right),
                          label: const Text('Próxima'),
                        ),
                        FilledButton.icon(
                          onPressed: rows.isEmpty || !download.supported
                              ? null
                              : () => export(rows),
                          icon: const Icon(Icons.file_download_outlined),
                          label: const Text('Exportar esta página (CSV)'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Até 30 registros por página. Busca, indicadores e exportação se referem somente à página exibida. O período considera a data de registro no servidor.',
                    ),
                    if (rows.isEmpty)
                      const AdminEmptyState(
                        title: 'Nenhum resultado nesta página',
                        detail:
                            'Ajuste a busca, os filtros ou o período. Para consultar outros registros, avance a página.',
                        icon: Icons.search_off,
                      ),
                    for (final r in rows)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: _entry(r),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    ],
  );

  Widget _entry(AdminRecord r) => ExpansionTile(
    tilePadding: EdgeInsets.zero,
    leading: Icon(
      feedback
          ? Icons.chat_bubble_outline
          : Icons.assignment_turned_in_outlined,
      color: AppColors.blueDark,
    ),
    title: Text(
      feedback ? feedbackLabel(r.data['resposta']) : r.text('rotaId'),
    ),
    subtitle: Text(
      feedback
          ? '${r.text('rotaId')} • ${reportDate(reportTimestamp(r.data['registradoEm']))}'
          : '${r.text('veiculoId')} • ${reportDate(reportTimestamp(r.data['criadoEm']))}',
    ),
    children: [
      if (!feedback && r.data['pontos'] is List)
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            icon: const Icon(Icons.timeline),
            label: const Text('Ver trajeto registrado'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => AdminRecordedTripScreen(
                  routeId: r.text('rotaId'),
                  points: recordedTripPoints(r.data['pontos']),
                ),
              ),
            ),
          ),
        ),
      Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: SelectableText(
            feedback
                ? 'Percurso: ${r.text('rotaId')}\nResposta: ${feedbackLabel(r.data['resposta'])}\nRegistrada em: ${reportDate(reportTimestamp(r.data['registradoEm']))}'
                : 'Recibo: ${r.id}\nPercurso: ${r.text('rotaId')}\nVeículo: ${r.text('veiculoId')}\nInício: ${reportDate(reportTimestamp(r.data['inicio']))}\nFim: ${reportDate(reportTimestamp(r.data['fim']))}\nDuração: ${durationLabel(executionDuration(r))}\nPontos GPS: ${r.text('totalPontos')}',
          ),
        ),
      ),
    ],
  );
}
