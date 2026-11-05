import '../widgets/admin_design.dart';
import '../widgets/admin_quick_navigation.dart';
import '../utils/app_colors.dart';
import 'package:flutter/material.dart';
import '../models/point_program_overview.dart';
import '../models/public_schedule.dart';
import '../services/admin_point_program_service.dart';
import 'admin_resident_diagnostic_screen.dart';
import 'admin_schedule_screen.dart';

class AdminPointProgramScreen extends StatefulWidget {
  const AdminPointProgramScreen({super.key, this.load});
  final Future<PointProgramPage> Function(String? after)? load;
  @override
  State<AdminPointProgramScreen> createState() => _ProgramState();
}

class _ProgramState extends State<AdminPointProgramScreen> {
  final cursors = <String?>[null];
  int page = 0;
  late Future<PointProgramPage> result;
  DateTime? checkedAt;
  String search = '';
  bool needsReview = false;
  @override
  void initState() {
    super.initState();
    refresh();
  }

  void refresh() {
    checkedAt = DateTime.now();
    result = widget.load != null
        ? widget.load!(cursors[page])
        : AdminPointProgramService().load(after: cursors[page]);
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      const AdminPageHeader(
        title: 'Programação por ponto',
        eyebrow: 'Atendimento • calendário do morador',
        subtitle:
            'Confira os dias de coleta das linhas aprovadas para cada ponto. Linhas diferentes podem atender o mesmo endereço.',
      ),
      Wrap(
        spacing: 12,
        runSpacing: 8,
        children: [
          FilledButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const AdminResidentDiagnosticScreen(),
              ),
            ),
            icon: const Icon(Icons.fact_check_outlined),
            label: const Text('Consultar morador'),
          ),
          OutlinedButton.icon(
            onPressed: () => setState(refresh),
            icon: const Icon(Icons.refresh),
            label: const Text('Atualizar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => Scaffold(
                  appBar: AppBar(title: const Text('Referências por bairro')),
                  body: const AdminScheduleScreen(),
                ),
              ),
            ),
            child: const Text('Referências por bairro'),
          ),
        ],
      ),
      const SizedBox(height: 12),
      const Text(
        'Para aprovar ou corrigir um atendimento: Percursos → abrir o percurso → revisar ruas e alertas reais. Esta página apenas consulta a programação publicada.',
      ),
      const SizedBox(height: 16),
      AdminSurface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              onChanged: (value) => setState(() => search = value),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                labelText: 'Buscar linha ou código nesta página',
              ),
            ),
            const SizedBox(height: 12),
            FilterChip(
              label: const Text('Somente vínculos que precisam de atenção'),
              selected: needsReview,
              onSelected: (value) => setState(() => needsReview = value),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      FutureBuilder<PointProgramPage>(
        future: result,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const LinearProgressIndicator();
          }
          if (snapshot.hasError) {
            return const Text(
              'Não foi possível consultar a programação no servidor. Confira a conexão e a sessão administrativa e tente atualizar.',
            );
          }
          final value = snapshot.data!;
          final filtered = value.items
              .where(
                (row) =>
                    adminSearchText(
                      '${row.id} ${row.line}',
                    ).contains(adminSearchText(search)) &&
                    (!needsReview || row.status != PointProgramStatus.ready),
              )
              .toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Página ${page + 1} • Consulta em ${checkedAt!.toLocal()}'),
              const SizedBox(height: 12),
              AdminMetricGrid(
                children: [
                  AdminMetric(
                    label: 'Programações nesta página',
                    value: '${value.items.length}',
                    detail: 'A consulta é paginada',
                    icon: Icons.event_note_outlined,
                  ),
                  AdminMetric(
                    label: 'Calendários consistentes',
                    value:
                        '${value.items.where((r) => r.status == PointProgramStatus.ready).length}',
                    detail: 'Não confirma entrega de avisos',
                    icon: Icons.check_circle_outline,
                  ),
                  AdminMetric(
                    label: 'Revisões necessárias',
                    value:
                        '${value.items.where((r) => r.status != PointProgramStatus.ready).length}',
                    detail: 'Confira vigência e atribuição',
                    icon: Icons.fact_check_outlined,
                    color: AppColors.blueDark,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                '${filtered.length} de ${value.items.length} vínculos exibidos nesta página. Os indicadores acima consideram a página completa.',
              ),
              if (filtered.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Nenhum vínculo para esta busca nesta página. Confira os filtros ou avance a página. Criar referência por bairro não habilita atendimento.',
                  ),
                ),
              for (final row in filtered)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          row.line,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text('Percurso: ${row.id}'),
                        Text(
                          'Dias: ${row.days.map((d) => PublicSchedule.dayNames[d - 1]).join(' • ')}',
                        ),
                        Text(
                          '${row.residents} morador(es) autorizado(s) no vínculo',
                        ),
                        if (row.validUntil != null)
                          Text('Vigência até ${row.validUntil!.toLocal()}'),
                        const SizedBox(height: 8),
                        AdminStatusBadge(
                          switch (row.status) {
                            PointProgramStatus.ready =>
                              'Calendário consistente',
                            PointProgramStatus.pending => 'Revisão necessária',
                            PointProgramStatus.awaitingDriver =>
                              'Aguardando motorista',
                            PointProgramStatus.expired => 'Vigência encerrada',
                          },
                          color: row.status == PointProgramStatus.ready
                              ? AppColors.operationalGreenDark
                              : AppColors.blueDark,
                        ),
                        for (final reason in row.reasons) Text('• $reason'),
                      ],
                    ),
                  ),
                ),
              const Text(
                'Calendário consistente não confirma início, GPS ou entrega de avisos. Use Consultar morador para conferir o ponto, a rua e a execução. O total de autorizações não comprova quantos pontos continuam válidos.',
              ),
              Wrap(
                spacing: 12,
                children: [
                  OutlinedButton(
                    onPressed: page == 0
                        ? null
                        : () => setState(() {
                            page--;
                            refresh();
                          }),
                    child: const Text('Anterior'),
                  ),
                  OutlinedButton(
                    onPressed: value.nextAfter == null
                        ? null
                        : () => setState(() {
                            if (cursors.length > page + 1) {
                              cursors.removeRange(page + 1, cursors.length);
                            }
                            cursors.add(value.nextAfter);
                            page++;
                            refresh();
                          }),
                    child: const Text('Próxima'),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    ],
  );
}
