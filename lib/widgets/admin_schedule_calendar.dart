import 'package:flutter/material.dart';
import '../models/admin_insights.dart';
import '../models/admin_schedule_calendar.dart';
import '../utils/app_colors.dart';
import 'admin_design.dart';

class AdminScheduleCalendar extends StatefulWidget {
  const AdminScheduleCalendar({
    super.key,
    required this.scales,
    required this.selected,
    required this.onSelected,
    this.now,
  });
  final List<AdminRecord> scales;
  final DateTime? selected, now;
  final ValueChanged<DateTime?> onSelected;
  @override
  State<AdminScheduleCalendar> createState() => _CalendarState();
}

class _CalendarState extends State<AdminScheduleCalendar> {
  late DateTime monday;
  void changeWeek(int days) {
    setState(() => monday = monday.add(Duration(days: days)));
    if (widget.selected != null) {
      widget.onSelected(widget.selected!.add(Duration(days: days)));
    }
  }

  @override
  void initState() {
    super.initState();
    monday = weekMonday(operationalToday(widget.now));
  }

  @override
  Widget build(BuildContext context) {
    final today = operationalToday(widget.now);
    final undated = widget.scales
        .where((s) => scaleOccursOn(s, today) == null)
        .length;
    return AdminSurface(
      title: 'Agenda semanal',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              IconButton(
                tooltip: 'Semana anterior',
                onPressed: () => changeWeek(-7),
                icon: const Icon(Icons.chevron_left),
              ),
              Text(
                '${calendarDayLabel(monday)} a ${calendarDayLabel(monday.add(const Duration(days: 6)))} • ${monday.year}${monday.add(const Duration(days: 6)).year != monday.year ? ' / ${monday.add(const Duration(days: 6)).year}' : ''}',
              ),
              IconButton(
                tooltip: 'Próxima semana',
                onPressed: () => changeWeek(7),
                icon: const Icon(Icons.chevron_right),
              ),
              TextButton(
                onPressed: () {
                  setState(() => monday = weekMonday(today));
                  widget.onSelected(today);
                },
                child: const Text('Hoje'),
              ),
              TextButton(
                onPressed: () => widget.onSelected(null),
                child: const Text('Todas as datas'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, bounds) {
              final columns = bounds.maxWidth >= 840
                  ? 7
                  : bounds.maxWidth >= 480
                  ? 4
                  : 2;
              final width = (bounds.maxWidth - (columns - 1) * 8) / columns;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var i = 0; i < 7; i++)
                    Builder(
                      builder: (context) {
                        final day = monday.add(Duration(days: i));
                        final selected = widget.selected == day;
                        final total = widget.scales
                            .where((s) => scaleOccursOn(s, day) == true)
                            .length;
                        return SizedBox(
                          width: width,
                          child: Semantics(
                            selected: selected,
                            button: true,
                            child: OutlinedButton(
                              onPressed: () =>
                                  widget.onSelected(selected ? null : day),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 14,
                                ),
                                backgroundColor: selected
                                    ? AppColors.navy
                                    : day == today
                                    ? AppColors.mint
                                    : Theme.of(context).colorScheme.surface,
                                foregroundColor: selected
                                    ? Colors.white
                                    : day == today
                                    ? AppColors.navy
                                    : Theme.of(context).colorScheme.onSurface,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    const [
                                      'Seg',
                                      'Ter',
                                      'Qua',
                                      'Qui',
                                      'Sex',
                                      'Sáb',
                                      'Dom',
                                    ][i],
                                  ),
                                  Text(
                                    calendarDayLabel(day),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 18,
                                    ),
                                  ),
                                  Text(
                                    '$total escala(s)',
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                  if (day == today)
                                    const Text(
                                      'Hoje',
                                      style: TextStyle(fontSize: 11),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Text(
            'Previsão pelos dias cadastrados, com os filtros atuais. Não confirma execução ou coleta. $undated cadastro(s) sem calendário válido aparecem em Todas as datas.',
            style: const TextStyle(fontSize: 12),
          ),
        ],
      ),
    );
  }
}
