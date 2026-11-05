import 'package:flutter/material.dart';
import '../models/public_schedule.dart';
import '../services/pickup_program_service.dart';
import '../utils/app_colors.dart';
import 'citizen_alternative_pickup_notice.dart';
import 'citizen_ui.dart';

class CitizenPickupProgramCard extends StatefulWidget {
  const CitizenPickupProgramCard({super.key, this.program, this.onDetails});
  final Stream<List<Map<String, dynamic>>>? program;
  final VoidCallback? onDetails;
  @override
  State<CitizenPickupProgramCard> createState() =>
      _CitizenPickupProgramCardState();
}

class _CitizenPickupProgramCardState extends State<CitizenPickupProgramCard> {
  late Stream<List<Map<String, dynamic>>> stream;
  @override
  void initState() {
    super.initState();
    load();
  }

  void load() {
    try {
      stream = widget.program ?? PickupProgramService().watch();
    } catch (error, stackTrace) {
      stream = Stream.error(error, stackTrace);
    }
  }

  List<int> daysOf(Map<String, dynamic> e) =>
      (e['diasSemana'] as List? ?? [])
          .whereType<int>()
          .where((d) => d >= 1 && d <= 7)
          .toSet()
          .toList()
        ..sort();
  @override
  Widget build(
    BuildContext context,
  ) => StreamBuilder<List<Map<String, dynamic>>>(
    stream: stream,
    builder: (context, snapshot) {
      final entries = snapshot.hasError
          ? <Map<String, dynamic>>[]
          : snapshot.data ?? [];
      final days = entries.expand(daysOf).toSet().toList()..sort();
      final waiting =
          snapshot.connectionState == ConnectionState.waiting &&
          !snapshot.hasData;
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const CitizenSectionHeading(
                icon: Icons.calendar_month_rounded,
                title: 'Programação de Coleta',
                subtitle: 'Os dias confirmados para o seu ponto.',
              ),
              const CitizenAlternativePickupNotice(),
              const SizedBox(height: 18),
              if (snapshot.hasError) ...[
                const CitizenCollectionStatus(
                  title: 'Vamos tentar novamente?',
                  message:
                      'Não foi possível consultar a programação. Confira a conexão.',
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  style: CitizenActionStyles.forContext(context),
                  onPressed: () => setState(load),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Tentar novamente'),
                ),
              ] else if (waiting) ...[
                const LinearProgressIndicator(),
                const SizedBox(height: 10),
                const Text('Consultando sua programação…'),
              ] else if (days.isEmpty)
                const CitizenCollectionStatus(
                  title: 'Programação em preparação',
                  message:
                      'Aguardando programação confirmada das linhas que atendem seu ponto.',
                )
              else ...[
                Text(
                  days.map((d) => PublicSchedule.dayNames[d - 1]).join(' • '),
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Theme.of(context).colorScheme.onSurface,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final compact =
                        constraints.maxWidth >= 250 &&
                        MediaQuery.textScalerOf(context).scale(12) <= 15;
                    final dayWidth = compact
                        ? ((constraints.maxWidth - 24) / 7).clamp(36.0, 60.0)
                        : 52.0;
                    return Wrap(
                      spacing: 4,
                      runSpacing: 8,
                      children: [
                        for (var d = 1; d <= 7; d++)
                          Semantics(
                            label:
                                '${PublicSchedule.dayNames[d - 1]}: ${days.contains(d) ? 'com coleta programada' : 'sem coleta programada'}',
                            excludeSemantics: true,
                            child: Container(
                              width: dayWidth,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: days.contains(d)
                                    ? AppColors.navy
                                    : AppColors.background,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    const [
                                      'SEG',
                                      'TER',
                                      'QUA',
                                      'QUI',
                                      'SEX',
                                      'SÁB',
                                      'DOM',
                                    ][d - 1],
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: days.contains(d)
                                          ? Colors.white
                                          : AppColors.textMuted,
                                    ),
                                  ),
                                  const SizedBox(height: 7),
                                  Icon(
                                    days.contains(d)
                                        ? Icons.check_circle_rounded
                                        : Icons.remove_rounded,
                                    size: 18,
                                    color: days.contains(d)
                                        ? AppColors.secondary
                                        : AppColors.textMuted,
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 14),
                for (final e in entries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: Text(
                      '${e['linhaNome'] ?? 'Linha de coleta'}: ${daysOf(e).map((d) => PublicSchedule.dayNames[d - 1]).join(' • ')}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textMuted,
                        height: 1.4,
                      ),
                    ),
                  ),
                const SizedBox(height: 6),
                const Text(
                  'O horário depende do andamento da coleta. Linhas diferentes podem atender seu ponto em dias diferentes.',
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
              ],
              if (widget.onDetails != null) ...[
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: CitizenActionStyles.forContext(context),
                    onPressed: widget.onDetails,
                    icon: const Icon(Icons.calendar_month_outlined),
                    label: const Text('Ver programação completa'),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}
