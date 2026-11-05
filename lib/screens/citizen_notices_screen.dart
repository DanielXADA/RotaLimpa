import 'package:flutter/material.dart';
import '../services/citizen_experience_store.dart';
import '../utils/app_colors.dart';

class CitizenNoticesScreen extends StatefulWidget {
  const CitizenNoticesScreen({
    super.key,
    required this.store,
    required this.onCurrent,
  });
  final CitizenExperienceStore store;
  final VoidCallback onCurrent;
  @override
  State<CitizenNoticesScreen> createState() => _NoticesState();
}

class _NoticesState extends State<CitizenNoticesScreen> {
  bool unreadOnly = false;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.store,
    builder: (context, _) {
      final notices = widget.store.notices
          .where((n) => !unreadOnly || !n.read)
          .toList();
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Avisos da sua coleta',
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          const Text(
            'Avisos registrados neste aparelho enquanto você acompanha a coleta. Abra o atendimento atual para conferir o que está disponível agora.',
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilterChip(
                label: const Text('Não lidos'),
                selected: unreadOnly,
                onSelected: (v) => setState(() => unreadOnly = v),
              ),
              TextButton(
                onPressed: widget.store.unread == 0
                    ? null
                    : () => widget.store.markRead(),
                child: const Text('Marcar todos como lidos'),
              ),
            ],
          ),
          if (notices.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Column(
                children: [
                  const Icon(
                    Icons.notifications_none_rounded,
                    size: 54,
                    color: AppColors.operationalGreenDark,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    unreadOnly
                        ? 'Você está em dia!'
                        : 'Seus avisos aparecerão aqui',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Os avisos dependem do atendimento aprovado para seu ponto.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          for (final n in notices)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          n.stage == 'passed'
                              ? Icons.task_alt
                              : Icons.local_shipping_outlined,
                          color: AppColors.operationalGreenDark,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            n.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 17,
                            ),
                          ),
                        ),
                        if (!n.read)
                          const Icon(
                            Icons.circle,
                            size: 10,
                            color: AppColors.operationalGreenDark,
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(n.message),
                    const SizedBox(height: 8),
                    Text(
                      '${n.line} • ${n.at.toLocal().day}/${n.at.toLocal().month} ${n.at.toLocal().hour.toString().padLeft(2, '0')}:${n.at.toLocal().minute.toString().padLeft(2, '0')}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: () {
                        widget.store.markRead(n.id);
                        widget.onCurrent();
                      },
                      icon: const Icon(Icons.arrow_forward),
                      label: const Text('Ver atendimento atual'),
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}
