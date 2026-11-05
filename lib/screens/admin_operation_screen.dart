import '../widgets/admin_design.dart';
import '../widgets/admin_quick_navigation.dart';
import '../widgets/admin_schedule_calendar.dart';
import '../models/admin_schedule_calendar.dart';
import '../models/admin_insights.dart';
import '../utils/app_colors.dart';
import 'admin_confirmation_dialog.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../models/operation_draft.dart';
import '../models/public_schedule.dart';
import '../services/admin_operation_service.dart';
import '../widgets/admin_trash_button.dart';

class AdminOperationScreen extends StatefulWidget {
  const AdminOperationScreen({
    super.key,
    this.firestore,
    this.groupByShift = false,
  });
  final FirebaseFirestore? firestore;
  final bool groupByShift;
  @override
  State<AdminOperationScreen> createState() => _AdminOperationScreenState();
}

class _AdminOperationScreenState extends State<AdminOperationScreen> {
  late final service = AdminOperationService(firestore: widget.firestore);
  String search = '',
      shiftFilter = 'Todos',
      statusFilter = 'Todas',
      assignmentFilter = 'Todas';
  String terminalFilter = 'Todos';
  late String viewMode = widget.groupByShift ? 'Por turno' : 'Lista';
  final searchController = TextEditingController();
  DateTime? selectedDay;
  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  late final scales = service.db.collection('escalas').snapshots();
  final busy = <String>{};
  Future<void> create({String? id, Map<String, dynamic>? initial}) async {
    try {
      final catalog = await service.catalog();
      if (!mounted) {
        return;
      }
      await showDialog<void>(
        context: context,
        builder: (_) => OperationDraftForm(
          catalog: catalog,
          initial: initial,
          save: (draft) => service.saveDraft(draft, id: id),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Não foi possível carregar os cadastros. Verifique a conexão.',
            ),
          ),
        );
      }
    }
  }

  Future<void> activateScale(
    String id,
    Map<String, dynamic> data, {
    bool reconcile = false,
  }) async {
    final selfService = data['modoAtribuicao'] == 'reivindicacao';
    final explanation = selfService
        ? 'A escala ficará disponível aos motoristas ativos deste terminal na janela de reivindicação configurada para o turno. O primeiro que confirmar receberá os percursos.'
        : reconcile
        ? 'O caminhão será reservado para esta conta e escala. A escala ativa atualmente reservada no veículo será cancelada, preservando o histórico. A troca será bloqueada se houver acompanhamento em andamento.'
        : data['linhaId'] != null
        ? 'A linha será reservada por dia e turno. Cancele a atribuição anterior antes de ativar; esta operação depende das regras de reservas.'
        : 'Esta escala passará a ser a atribuição do motorista. A escala anterior será substituída somente se não houver acompanhamento em andamento.';
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          selfService
              ? 'Disponibilizar escala?'
              : reconcile
              ? 'Usar esta escala no veículo?'
              : 'Ativar escala?',
        ),
        content: Text(
          '${selfService ? 'Linha disponível aos motoristas' : 'Motorista: ${data['motorista']}'}\nTurno: ${data['turno']}\n$explanation',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Voltar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              selfService
                  ? 'Disponibilizar'
                  : reconcile
                  ? 'Confirmar atribuição'
                  : 'Ativar escala',
            ),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) {
      return;
    }
    if (!await confirmAdminAction(
          context,
          title: 'Confirmar atribuição',
          detail: explanation,
        ) ||
        !mounted) {
      return;
    }
    setState(() => busy.add(id));
    try {
      if (reconcile) {
        await service.reconcileVehicle(id);
      } else {
        await service.activate(id);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              selfService
                  ? 'Escala disponível para reivindicação no GPS RL.'
                  : 'Escala ativada. Atualize a escala no aplicativo do caminhão.',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is StateError
                  ? error.message.toString()
                  : 'Não foi possível ativar a escala. O rascunho foi preservado.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => busy.remove(id));
      }
    }
  }

  @override
  Widget build(
    BuildContext context,
  ) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
    stream: scales,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const AdminEmptyState(
          title: 'Não foi possível consultar as escalas.',
          detail: 'Confira a conexão e a sessão administrativa.',
          icon: Icons.cloud_off_outlined,
        );
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final all = snapshot.data!.docs
          .where((d) => d.data()['arquivado'] != true)
          .toList();
      final terminalIds =
          all
              .map((d) => d.data()['terminalId'])
              .whereType<String>()
              .where((s) => s.isNotEmpty)
              .toSet()
              .toList()
            ..sort();
      final effectiveTerminal = terminalIds.contains(terminalFilter)
          ? terminalFilter
          : 'Todos';
      final filteredByFields = all.where((d) {
        final data = d.data();
        return adminSearchText(
              '${d.id} ${data['linhaNome'] ?? ''} ${data['motorista'] ?? ''} ${data['bairrosSequencia'] ?? ''} ${data['terminalId'] ?? ''}',
            ).contains(adminSearchText(search)) &&
            (effectiveTerminal == 'Todos' ||
                data['terminalId'] == effectiveTerminal) &&
            (shiftFilter == 'Todos' || data['turno'] == shiftFilter) &&
            (statusFilter == 'Todas' || data['status'] == statusFilter) &&
            (assignmentFilter == 'Todas' ||
                (assignmentFilter == 'Reivindicação'
                    ? data['modoAtribuicao'] == 'reivindicacao'
                    : data['modoAtribuicao'] != 'reivindicacao'));
      }).toList();
      final filtered = filteredByFields
          .where(
            (d) =>
                selectedDay == null ||
                scaleOccursOn(AdminRecord(d.id, d.data()), selectedDay!) ==
                    true,
          )
          .toList();
      Widget card(QueryDocumentSnapshot<Map<String, dynamic>> d) {
        final data = d.data();
        final names = data['bairrosSequencia'];
        final sequence = names is List
            ? names.join(' → ')
            : 'Consulte os percursos cadastrados da escala';
        final days = data['diasSemana'];
        final dayNames = days is List
            ? days
                  .whereType<int>()
                  .where((i) => i >= 1 && i <= 7)
                  .map((i) => PublicSchedule.dayNames[i - 1])
                  .join(' • ')
            : 'Calendário não informado';
        return Card(
          margin: const EdgeInsets.all(12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      (data['linhaNome'] ?? 'Escala de coleta').toString(),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    AdminStatusBadge(
                      (data['status'] ?? 'Não informado').toString(),
                      color: data['status'] == 'Cancelada'
                          ? AppColors.error
                          : data['status'] == 'Rascunho'
                          ? AppColors.blueDark
                          : AppColors.operationalGreenDark,
                    ),
                    AdminStatusBadge(
                      data['modoAtribuicao'] == 'reivindicacao'
                          ? 'Reivindicação pelo GPS RL'
                          : 'Atribuição administrativa',
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Responsável: ${data['motorista'] ?? 'Aguardando motorista'}',
                ),
                Text(
                  data['modoAtribuicao'] == 'reivindicacao'
                      ? 'Veículo opcional • ${data['terminalId'] ?? 'Terminal não informado'}'
                      : 'Veículo: ${data['veiculoNome'] ?? data['veiculoId'] ?? 'Não informado'}',
                ),
                Text('$dayNames • ${data['turno'] ?? 'Turno não informado'}'),
                const SizedBox(height: 8),
                Text(sequence),
                if (data['status'] == 'Ativa' &&
                    data['modoAtribuicao'] != 'reivindicacao')
                  TextButton(
                    onPressed: busy.contains(d.id)
                        ? null
                        : () => activateScale(d.id, data, reconcile: true),
                    child: const Text('Usar esta escala no veículo'),
                  ),
                if (data['status'] == 'Rascunho' && data['arquivado'] != true)
                  TextButton.icon(
                    onPressed: busy.contains(d.id)
                        ? null
                        : () => create(id: d.id, initial: data),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Editar rascunho'),
                  ),
                if (['Ativa', 'Cancelada'].contains(data['status']))
                  TextButton.icon(
                    onPressed: () => create(initial: data),
                    icon: const Icon(Icons.copy_outlined),
                    label: const Text('Preparar nova versão'),
                  ),
                AdminTrashButton(
                  collection: 'escalas',
                  id: d.id,
                  name:
                      (data['linhaNome'] ??
                              'Escala ${data['turno'] ?? ''} • $sequence')
                          .toString(),
                ),
                if (data['status'] == 'Rascunho' && data['arquivado'] != true)
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton(
                      onPressed: busy.contains(d.id)
                          ? null
                          : () => activateScale(d.id, data),
                      child: Text(
                        data['modoAtribuicao'] == 'reivindicacao'
                            ? 'Disponibilizar escala'
                            : 'Ativar escala',
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      }

      Widget selector(
        String label,
        String value,
        List<String> options,
        ValueChanged<String> change,
      ) => SizedBox(
        width: 190,
        child: DropdownButtonFormField<String>(
          key: ValueKey('$label:$value'),
          initialValue: value,
          isExpanded: true,
          decoration: InputDecoration(labelText: label),
          items: options
              .map((s) => DropdownMenuItem(value: s, child: Text(s)))
              .toList(),
          onChanged: (v) => setState(() => change(v!)),
        ),
      );
      return ListView(
        children: [
          AdminPageHeader(
            title: 'Escalas de coleta',
            eyebrow: 'Operação • atribuições e turnos',
            subtitle:
                'Prepare percursos, acompanhe as atribuições e confira as ofertas aos motoristas.',
            actions: [
              FilledButton.icon(
                onPressed: create,
                icon: const Icon(Icons.add),
                label: const Text('Nova escala'),
              ),
            ],
          ),
          AdminMetricGrid(
            children: [
              AdminMetric(
                label: 'Escalas ativas',
                value:
                    '${all.where((d) => d.data()['status'] == 'Ativa').length}',
                detail: 'Atribuições vigentes; não confirma GPS',
                icon: Icons.calendar_month_outlined,
              ),
              AdminMetric(
                label: 'Disponíveis',
                value:
                    '${all.where((d) => d.data()['status'] == 'Disponível').length}',
                detail: 'Ofertas sujeitas à janela do turno',
                icon: Icons.assignment_ind_outlined,
                color: AppColors.blueDark,
              ),
              AdminMetric(
                label: 'Em preparação',
                value:
                    '${all.where((d) => d.data()['status'] == 'Rascunho').length}',
                detail: 'Rascunhos sem ativação',
                icon: Icons.edit_note_outlined,
                color: AppColors.blueDark,
              ),
              AdminMetric(
                label: 'Total cadastrado',
                value: '${all.length}',
                detail: 'Registros fora da Lixeira',
                icon: Icons.view_list_outlined,
              ),
            ],
          ),
          const SizedBox(height: 20),
          AdminSurface(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: searchController,
                  onChanged: (v) => setState(() => search = v),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText:
                        'Buscar código, linha, motorista, percurso ou terminal',
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    selector('Turno', shiftFilter, [
                      'Todos',
                      'Manhã',
                      'Tarde',
                      'Noite',
                    ], (v) => shiftFilter = v),
                    selector('Situação', statusFilter, [
                      'Todas',
                      'Rascunho',
                      'Disponível',
                      'Ativa',
                      'Cancelada',
                    ], (v) => statusFilter = v),
                    selector('Atribuição', assignmentFilter, [
                      'Todas',
                      'Reivindicação',
                      'Administrativa',
                    ], (v) => assignmentFilter = v),
                    selector(
                      'Terminal',
                      terminalIds.contains(terminalFilter)
                          ? terminalFilter
                          : 'Todos',
                      ['Todos', ...terminalIds],
                      (v) => terminalFilter = v,
                    ),
                    TextButton.icon(
                      onPressed: () => setState(() {
                        searchController.clear();
                        search = '';
                        shiftFilter = 'Todos';
                        statusFilter = 'Todas';
                        assignmentFilter = 'Todas';
                        terminalFilter = 'Todos';
                        selectedDay = null;
                      }),
                      icon: const Icon(Icons.filter_alt_off_outlined),
                      label: const Text('Limpar filtros'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AdminScheduleCalendar(
            scales: filteredByFields
                .map((d) => AdminRecord(d.id, d.data()))
                .toList(),
            selected: selectedDay,
            onSelected: (day) => setState(() => selectedDay = day),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final mode in ['Lista', 'Por turno'])
                ChoiceChip(
                  label: Text(mode),
                  selected: viewMode == mode,
                  onSelected: (_) => setState(() => viewMode = mode),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text('${filtered.length} de ${all.length} escalas'),
          if (selectedDay != null)
            Text(
              'Dia selecionado: ${calendarDayLabel(selectedDay!)} • ${selectedDay!.year}',
            ),
          const SizedBox(height: 12),
          if (filtered.isEmpty)
            const AdminEmptyState(
              title: 'Nenhuma escala para os filtros selecionados.',
              detail: 'Revise os filtros ou prepare uma nova escala.',
              icon: Icons.event_busy_outlined,
            ),
          if (viewMode == 'Lista') ...[
            for (final d in filtered) card(d),
          ] else
            LayoutBuilder(
              builder: (context, bounds) {
                final columns = bounds.maxWidth >= 1100 ? 3 : 1;
                return Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: [
                    for (final shift in [
                      'Manhã',
                      'Tarde',
                      'Noite',
                      if (filtered.any(
                        (d) => ![
                          'Manhã',
                          'Tarde',
                          'Noite',
                        ].contains(d.data()['turno']),
                      ))
                        'Sem turno válido',
                    ])
                      SizedBox(
                        width: (bounds.maxWidth - (columns - 1) * 16) / columns,
                        child: AdminSurface(
                          title: shift,
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            children: [
                              for (final d in filtered.where(
                                (d) => shift == 'Sem turno válido'
                                    ? ![
                                        'Manhã',
                                        'Tarde',
                                        'Noite',
                                      ].contains(d.data()['turno'])
                                    : d.data()['turno'] == shift,
                              ))
                                card(d),
                              if (!filtered.any(
                                (d) => shift == 'Sem turno válido'
                                    ? ![
                                        'Manhã',
                                        'Tarde',
                                        'Noite',
                                      ].contains(d.data()['turno'])
                                    : d.data()['turno'] == shift,
                              ))
                                const Text('Nenhuma escala neste turno.'),
                            ],
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          const SizedBox(height: 12),
          const AdminNotice(
            'Rascunhos não alteram a atribuição do caminhão. As ofertas no GPS RL respeitam o terminal, o turno e a janela de reivindicação.',
          ),
        ],
      );
    },
  );
}

class OperationDraftForm extends StatefulWidget {
  const OperationDraftForm({
    super.key,
    required this.catalog,
    required this.save,
    this.initial,
  });
  final Map<String, dynamic>? initial;
  final OperationCatalog catalog;
  final Future<String> Function(OperationDraft) save;
  @override
  State<OperationDraftForm> createState() => _OperationDraftFormState();
}

class _OperationDraftFormState extends State<OperationDraftForm> {
  OperationOption? driver, vehicle, course, terminal, line;
  bool byLine = true, selfService = true;
  final selected = <OperationOption>[];
  final days = <int>{};
  String shift = 'Manhã';
  String? error;
  bool saving = false;
  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    if (initial == null) return;
    byLine = initial['linhaId'] != null;
    selfService = initial['modoAtribuicao'] == 'reivindicacao';
    for (final option in widget.catalog.terminals) {
      if (option.id == initial['terminalId']) terminal = option;
    }
    for (final option in widget.catalog.lines) {
      if (option.id == initial['linhaId']) line = option;
    }
    for (final option in widget.catalog.drivers) {
      if (option.id == initial['motoristaUid']) driver = option;
    }
    for (final option in widget.catalog.vehicles) {
      if (option.id == initial['veiculoId']) vehicle = option;
    }
    for (final id in (initial['percursosIds'] as List? ?? [])) {
      for (final option in widget.catalog.courses) {
        if (option.id == id) selected.add(option);
      }
    }
    if (byLine) {
      if (terminal == null || driver?.terminalId != terminal?.id) driver = null;
      if (terminal == null || vehicle?.terminalId != terminal?.id) {
        vehicle = null;
      }
    }
    days.addAll((initial['diasSemana'] as List? ?? []).whereType<int>());
    if (PublicSchedule.periods.contains(initial['turno']) &&
        initial['turno'] != 'Horário variável') {
      shift = initial['turno'];
    }
  }

  Future<void> save() async {
    setState(() => error = null);
    try {
      if (!selfService && (driver == null || vehicle == null)) {
        throw const FormatException('Escolha motorista e veículo.');
      }
      if (byLine && (terminal == null || line == null)) {
        throw const FormatException('Escolha o terminal e a linha.');
      }
      final draft = OperationDraft(
        driver: driver,
        vehicle: vehicle,
        courses: selected,
        days: days.toList(),
        shift: shift,
        terminalId: byLine ? terminal!.id : null,
        lineId: byLine ? line!.id : null,
        selfService: selfService,
      );
      setState(() => saving = true);
      await widget.save(draft);
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Rascunho salvo. A escala atual foi preservada.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is FormatException
              ? e.message
              : 'Não foi possível salvar. Atualize os cadastros e tente novamente.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  Widget selector(
    String label,
    List<OperationOption> options,
    OperationOption? value,
    void Function(OperationOption?) change,
  ) => DropdownButtonFormField<OperationOption>(
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: options
        .map(
          (o) => DropdownMenuItem(
            value: o,
            child: Text(
              o.email.isNotEmpty && o.name != o.email
                  ? '${o.name} • ${o.email}'
                  : o.name,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        )
        .toList(),
    onChanged: saving ? null : change,
  );
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Nova escala'),
    content: SizedBox(
      width: 620,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Disponível para reivindicação'),
              subtitle: const Text(
                'Motoristas deste terminal poderão assumir a escala dentro da janela do turno. O veículo será opcional.',
              ),
              value: selfService,
              onChanged: saving
                  ? null
                  : (value) => setState(() {
                      selfService = value;
                      if (value) {
                        byLine = true;
                        driver = null;
                        vehicle = null;
                      }
                    }),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Atribuir uma linha do terminal'),
              subtitle: const Text(
                'A ativação depende da proteção de reservas. Cadastros atuais são preservados.',
              ),
              value: byLine,
              onChanged: saving || selfService
                  ? null
                  : (value) => setState(() {
                      byLine = value;
                      terminal = null;
                      line = null;
                      driver = null;
                      vehicle = null;
                      selected.clear();
                    }),
            ),
            if (byLine) ...[
              selector(
                'Terminal',
                widget.catalog.terminals,
                terminal,
                (value) => setState(() {
                  terminal = value;
                  line = null;
                  driver = null;
                  vehicle = null;
                  selected.clear();
                }),
              ),
              KeyedSubtree(
                key: ValueKey('line_${terminal?.id}'),
                child: selector(
                  'Linha de coleta',
                  widget.catalog.lines
                      .where((l) => l.terminalId == terminal?.id)
                      .toList(),
                  line,
                  (value) => setState(() {
                    line = value;
                    selected.clear();
                    if (value != null) {
                      for (final id in value.courseIds) {
                        final matches = widget.catalog.courses.where(
                          (c) => c.id == id,
                        );
                        if (matches.isNotEmpty) selected.add(matches.first);
                      }
                    }
                  }),
                ),
              ),
              Text(
                selfService
                    ? 'A sequência é definida pela linha. Somente motoristas ativos deste terminal verão a oferta.'
                    : 'A sequência é definida no cadastro da linha. Motoristas e caminhões precisam estar vinculados ao terminal.',
              ),
            ],
            if (!selfService)
              KeyedSubtree(
                key: ValueKey('driver_${byLine}_${terminal?.id}'),
                child: selector(
                  'Motorista',
                  widget.catalog.drivers
                      .where(
                        (d) =>
                            !byLine ||
                            (terminal != null && d.terminalId == terminal!.id),
                      )
                      .toList(),
                  driver,
                  (v) => setState(() => driver = v),
                ),
              ),
            if (!selfService)
              KeyedSubtree(
                key: ValueKey('vehicle_${byLine}_${terminal?.id}'),
                child: selector(
                  'Veículo ativo',
                  widget.catalog.vehicles
                      .where(
                        (v) =>
                            !byLine ||
                            (terminal != null && v.terminalId == terminal!.id),
                      )
                      .toList(),
                  vehicle,
                  (v) => setState(() => vehicle = v),
                ),
              ),
            DropdownButtonFormField<String>(
              initialValue: shift,
              decoration: const InputDecoration(labelText: 'Turno'),
              items: [
                'Manhã',
                'Tarde',
                'Noite',
              ].map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
              onChanged: saving ? null : (v) => setState(() => shift = v!),
            ),
            const SizedBox(height: 12),
            const Text('Dias da semana'),
            Wrap(
              spacing: 6,
              children: [
                for (var i = 1; i <= 7; i++)
                  FilterChip(
                    label: Text(PublicSchedule.dayNames[i - 1]),
                    selected: days.contains(i),
                    onSelected: saving
                        ? null
                        : (on) =>
                              setState(() => on ? days.add(i) : days.remove(i)),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'Horário de chegada variável conforme os bairros anteriores.',
            ),
            if (!byLine)
              selector(
                'Percurso',
                widget.catalog.courses,
                course,
                (v) => setState(() => course = v),
              ),
            if (!byLine)
              TextButton.icon(
                onPressed:
                    saving ||
                        course == null ||
                        selected.any((c) => c.id == course!.id)
                    ? null
                    : () => setState(() => selected.add(course!)),
                icon: const Icon(Icons.add),
                label: const Text('Adicionar à sequência'),
              ),
            for (var i = 0; i < selected.length; i++)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${i + 1}. ${selected[i].name}'),
                subtitle: Text(
                  selected[i].operational
                      ? 'Liberado para operação'
                      : 'Liberação operacional pendente',
                ),
                trailing: byLine
                    ? null
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Mover para cima',
                            onPressed: saving || i == 0
                                ? null
                                : () => setState(() {
                                    final item = selected.removeAt(i);
                                    selected.insert(i - 1, item);
                                  }),
                            icon: const Icon(Icons.arrow_upward),
                          ),
                          IconButton(
                            tooltip: 'Mover para baixo',
                            onPressed: saving || i == selected.length - 1
                                ? null
                                : () => setState(() {
                                    final item = selected.removeAt(i);
                                    selected.insert(i + 1, item);
                                  }),
                            icon: const Icon(Icons.arrow_downward),
                          ),
                          IconButton(
                            tooltip: 'Remover percurso',
                            onPressed: saving
                                ? null
                                : () => setState(() => selected.removeAt(i)),
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
              ),
            if (widget.catalog.courses.isEmpty ||
                (!selfService &&
                    (widget.catalog.drivers.isEmpty ||
                        widget.catalog.vehicles.isEmpty)))
              Text(
                selfService
                    ? 'É necessário ter terminal, linha e percurso operacional.'
                    : 'É necessário ter motorista, veículo ativo e percurso cadastrados.',
              ),
            if (error != null)
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: saving ? null : () => Navigator.pop(context),
        child: const Text('Voltar'),
      ),
      FilledButton(
        onPressed: saving ? null : save,
        child: Text(saving ? 'Salvando…' : 'Salvar rascunho'),
      ),
    ],
  );
}
