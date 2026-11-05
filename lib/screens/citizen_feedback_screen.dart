import 'package:flutter/material.dart';
import '../features/citizen/data/collection_feedback_repository.dart';
import '../utils/app_colors.dart';

class CitizenFeedbackScreen extends StatefulWidget {
  const CitizenFeedbackScreen({
    super.key,
    required this.line,
    required this.save,
  });
  final String line;
  final Future<void> Function(CollectionFeedbackAnswer) save;
  @override
  State<CitizenFeedbackScreen> createState() => _FeedbackState();
}

class _FeedbackState extends State<CitizenFeedbackScreen> {
  CollectionFeedbackAnswer? selected;
  bool saving = false, saved = false;
  String? error;
  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: Scaffold(
      appBar: AppBar(title: const Text('Como foi a coleta?')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(widget.line, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 16),
          Icon(
            saved ? Icons.task_alt : Icons.recycling_outlined,
            color: AppColors.operationalGreenDark,
            size: 58,
          ),
          const SizedBox(height: 20),
          Text(
            saved
                ? 'Obrigado pelo retorno!'
                : 'Como foi a coleta no seu ponto?',
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          Text(
            saved
                ? 'Sua resposta foi registrada.'
                : 'Sua resposta ajuda a acompanhar o atendimento. Escolha a opção que melhor descreve sua coleta.',
          ),
          const SizedBox(height: 24),
          if (!saved) ...[
            for (final option in [
              (
                CollectionFeedbackAnswer.collected,
                Icons.thumb_up_outlined,
                'Meu lixo foi coletado',
                'Tudo certo com a coleta.',
              ),
              (
                CollectionFeedbackAnswer.missed,
                Icons.event_busy_outlined,
                'Perdi a coleta',
                'Não consegui deixar o lixo a tempo.',
              ),
              (
                CollectionFeedbackAnswer.nextTime,
                Icons.event_repeat_outlined,
                'Deixei para a próxima',
                'Preferi aguardar o próximo atendimento.',
              ),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: BorderSide(
                      color: selected == option.$1
                          ? AppColors.operationalGreenDark
                          : Theme.of(context).colorScheme.outlineVariant,
                      width: selected == option.$1 ? 2 : 1,
                    ),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(16),
                    leading: Icon(option.$2),
                    title: Text(
                      option.$3,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(option.$4),
                    trailing: Icon(
                      selected == option.$1
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                    ),
                    onTap: saving
                        ? null
                        : () => setState(() => selected = option.$1),
                  ),
                ),
              ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            FilledButton(
              onPressed: selected == null || saving
                  ? null
                  : () async {
                      setState(() {
                        saving = true;
                        error = null;
                      });
                      try {
                        await widget.save(selected!);
                        if (mounted) setState(() => saved = true);
                      } catch (_) {
                        if (mounted) {
                          setState(
                            () => error =
                                'Não foi possível confirmar o envio. Sua escolha foi mantida; tente novamente.',
                          );
                        }
                      } finally {
                        if (mounted) setState(() => saving = false);
                      }
                    },
              child: Text(saving ? 'Enviando…' : 'Enviar resposta'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(context),
              child: const Text('Responder depois'),
            ),
          ] else
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Voltar ao atendimento'),
            ),
        ],
      ),
    ),
  );
}
