import 'admin_confirmation_dialog.dart';
import 'package:flutter/material.dart';
import '../models/public_schedule.dart';
import '../services/public_schedule_service.dart';

class AdminScheduleScreen extends StatefulWidget {
  const AdminScheduleScreen({super.key});
  @override
  State<AdminScheduleScreen> createState() => _AdminScheduleScreenState();
}

class _AdminScheduleScreenState extends State<AdminScheduleScreen> {
  final service = const PublicScheduleService();
  late final schedules = service.watch(administrative: true);
  final busy = <String>{};
  Future<void> _toggle(PublicSchedule schedule) async {
    if (busy.contains(schedule.id)) return;
    if (!await confirmAdminAction(
          context,
          title: 'Confirmar publicação',
          detail:
              'Esta alteração muda a referência por bairro de ${schedule.bairro}. O calendário do ponto e os alertas dependem das linhas e associações aprovadas.',
        ) ||
        !mounted) {
      return;
    }
    setState(() {
      busy.add(schedule.id);
    });
    try {
      await service.setPublished(schedule.id, !schedule.publicado);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível alterar a publicação.'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          busy.remove(schedule.id);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.all(16),
        child: FilledButton.icon(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (_) => const _ScheduleForm(),
          ),
          icon: const Icon(Icons.add),
          label: const Text('Novo cronograma'),
        ),
      ),
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16),
        child: Text(
          'Referência por bairro. O calendário do morador é determinado pelas linhas aprovadas para seu ponto. Publicar aqui não associa pontos nem habilita alertas reais.',
        ),
      ),
      Expanded(
        child: StreamBuilder<List<PublicSchedule>>(
          stream: schedules,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Center(
                child: Text(
                  'Não foi possível consultar os cronogramas. Confira a conexão e as permissões.',
                ),
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.data!.isEmpty) {
              return const Center(child: Text('Nenhum cronograma cadastrado.'));
            }
            return ListView(
              children: snapshot.data!
                  .map(
                    (s) => Card(
                      child: ListTile(
                        title: Text(s.bairro),
                        subtitle: Text(
                          '${s.diasDescricao}\n${s.periodo} • ${s.publicado ? 'Publicado' : 'Rascunho'}',
                        ),
                        isThreeLine: true,
                        trailing: Wrap(
                          children: [
                            IconButton(
                              tooltip: 'Editar cronograma',
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: () => showDialog<void>(
                                context: context,
                                builder: (_) => _ScheduleForm(initial: s),
                              ),
                            ),
                            TextButton(
                              onPressed: busy.contains(s.id)
                                  ? null
                                  : () => _toggle(s),
                              child: Text(
                                s.publicado ? 'Retirar publicação' : 'Publicar',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                  .toList(),
            );
          },
        ),
      ),
    ],
  );
}

class _ScheduleForm extends StatefulWidget {
  const _ScheduleForm({this.initial});
  final PublicSchedule? initial;
  @override
  State<_ScheduleForm> createState() => _ScheduleFormState();
}

class _ScheduleFormState extends State<_ScheduleForm> {
  final bairro = TextEditingController();
  final days = <int>{};
  String period = 'Horário variável';
  String? error;
  bool saving = false;
  @override
  void initState() {
    super.initState();
    final s = widget.initial;
    if (s != null) {
      bairro.text = s.bairro;
      days.addAll(s.diasSemana);
      period = s.periodo;
    }
  }

  @override
  void dispose() {
    bairro.dispose();
    super.dispose();
  }

  Future<void> _save(bool published) async {
    if (saving) return;
    PublicSchedule schedule;
    try {
      schedule = PublicSchedule(
        id: widget.initial?.id ?? '',
        bairro: bairro.text,
        diasSemana: days.toList(),
        periodo: period,
        publicado: published,
      );
    } on FormatException catch (e) {
      setState(() {
        error = e.message;
      });
      return;
    }
    if ((published || widget.initial?.publicado == true) &&
        (!await confirmAdminAction(
              context,
              title: 'Confirmar cronograma',
              detail: 'A programação publicada para os cidadãos será alterada.',
            ) ||
            !mounted)) {
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      if (widget.initial == null) {
        await const PublicScheduleService().create(schedule);
      } else {
        await const PublicScheduleService().update(schedule);
      }
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() {
          saving = false;
          error =
              'Não foi possível salvar. Confira a conexão e a permissão administrativa.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Cronograma por bairro'),
    content: SizedBox(
      width: 480,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: bairro,
              enabled: !saving,
              maxLength: 100,
              decoration: const InputDecoration(labelText: 'Bairro de Belém'),
            ),
            const SizedBox(height: 12),
            const Text('Dias de coleta'),
            Wrap(
              spacing: 6,
              children: List.generate(
                7,
                (index) => FilterChip(
                  label: Text(PublicSchedule.dayNames[index]),
                  selected: days.contains(index + 1),
                  onSelected: saving
                      ? null
                      : (selected) => setState(() {
                          if (selected) {
                            days.add(index + 1);
                          } else {
                            days.remove(index + 1);
                          }
                        }),
                ),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButton<String>(
              value: period,
              isExpanded: true,
              items: PublicSchedule.periods
                  .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                  .toList(),
              onChanged: saving
                  ? null
                  : (value) => setState(() {
                      period = value!;
                    }),
            ),
            const Text('Horário variável não informa uma previsão de chegada.'),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(error!, style: const TextStyle(color: Colors.red)),
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: saving ? null : () => Navigator.of(context).pop(),
        child: const Text('Cancelar'),
      ),
      TextButton(
        onPressed: saving ? null : () => _save(false),
        child: const Text('Salvar rascunho'),
      ),
      FilledButton(
        onPressed: saving ? null : () => _save(true),
        child: Text(saving ? 'Salvando…' : 'Publicar para cidadãos'),
      ),
    ],
  );
}
