import '../widgets/admin_design.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../models/collection_terminal.dart';
import '../models/map_test_course.dart';
import 'admin_map_course_screen.dart';
import '../services/admin_terminal_service.dart';
import 'admin_confirmation_dialog.dart';
import 'admin_terminal_resources_form.dart';

class AdminTerminalScreen extends StatefulWidget {
  const AdminTerminalScreen({super.key, this.service});
  final AdminTerminalService? service;
  @override
  State<AdminTerminalScreen> createState() => _AdminTerminalScreenState();
}

class _AdminTerminalScreenState extends State<AdminTerminalScreen> {
  late final service = widget.service ?? AdminTerminalService();
  late Future<bool> readiness = service.enabled();
  String? terminalId;
  String lineSearch = '';

  Future<void> form({
    bool line = false,
    String? id,
    Map<String, dynamic>? initial,
  }) async {
    try {
      final courses = line
          ? await service.db.collection('percursos').get()
          : null;
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (_) => _TerminalForm(
          line: line,
          service: service,
          terminalId: terminalId,
          initial: initial,
          edit: id != null,
          courses: {
            for (final d
                in courses?.docs ??
                    <QueryDocumentSnapshot<Map<String, dynamic>>>[])
              if (d.data()['arquivado'] != true)
                d.id: (d.data()['nome'] ?? d.data()['bairro'] ?? d.id)
                    .toString(),
          },
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Não foi possível carregar os percursos. Confira a conexão.',
            ),
          ),
        );
      }
    }
  }

  Future<void> simulateLine(String lineId) async {
    try {
      final line =
          (await service.db
                  .collection('linhas')
                  .doc(lineId)
                  .get(const GetOptions(source: Source.server)))
              .data();
      if (line == null || line['ativo'] != true) {
        throw StateError('Esta linha está indisponível.');
      }
      final ids = List<String>.from(line['percursosIds'] ?? []);
      if (ids.isEmpty) throw StateError('A linha não tem percursos.');
      String? id = ids.first;
      if (ids.length > 1) {
        if (!mounted) return;
        id = await showDialog<String>(
          context: context,
          builder: (context) => SimpleDialog(
            title: const Text('Escolha a etapa para simular'),
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Cada etapa é testada separadamente, na ordem da linha.',
                ),
              ),
              for (var i = 0; i < ids.length; i++)
                SimpleDialogOption(
                  onPressed: () => Navigator.pop(context, ids[i]),
                  child: Text('Etapa ${i + 1}'),
                ),
            ],
          ),
        );
      }
      if (id == null) return;
      final data =
          (await service.db
                  .collection('percursos')
                  .doc(id)
                  .get(const GetOptions(source: Source.server)))
              .data();
      if (data == null ||
          data['arquivado'] == true ||
          data['somenteTeste'] != true ||
          data['liberadoOperacao'] == true) {
        throw StateError(
          'Escolha um percurso marcado exclusivamente para teste.',
        );
      }
      final course = MapTestCourse.fromMap(data);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => AdminMapCourseScreen(courseId: id, course: course),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is StateError
                ? e.message.toString()
                : e is FormatException
                ? e.message
                : 'Não foi possível abrir o teste. Confira a conexão e o percurso.',
          ),
        ),
      );
    }
  }

  Future<void> bindResources() async {
    final id = terminalId;
    if (id == null) return;
    try {
      final results = await Future.wait([
        service.db
            .collection('usuarios')
            .where('tipo', isEqualTo: 'motorista')
            .get(),
        service.db.collection('veiculos').where('ativo', isEqualTo: true).get(),
      ]);
      Map<String, String> options(int index) => {
        for (final d in results[index].docs)
          if (d.data()['arquivado'] != true &&
              d.data()['ativo'] != false &&
              (d.data()['terminalId'] == null ||
                  d.data()['terminalId'] == '' ||
                  d.data()['terminalId'] == id))
            d.id:
                (d.data()['nome'] ??
                        d.data()['motorista'] ??
                        d.data()['email'] ??
                        d.id)
                    .toString(),
      };
      if (!mounted) return;
      final saved = await showDialog<bool>(
        context: context,
        builder: (_) => TerminalResourcesForm(
          service: service,
          terminalId: id,
          drivers: options(0),
          vehicles: options(1),
        ),
      );
      if (saved == true && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Vínculo salvo. A escala atual foi preservada.'),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Não foi possível carregar motoristas e caminhões. Confira a conexão.',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
    future: readiness,
    builder: (context, status) {
      if (status.connectionState == ConnectionState.waiting) {
        return const Center(child: CircularProgressIndicator());
      }
      if (status.data != true) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.hub_outlined, size: 48),
                const SizedBox(height: 16),
                const Text(
                  'Terminais e linhas',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Text(
                  status.hasError
                      ? 'Não foi possível conferir a ativação. Confira a conexão.'
                      : 'O cadastro está preparado e aguarda a publicação da proteção no Firebase.',
                ),
                const SizedBox(height: 8),
                const Text(
                  'As escalas e os aplicativos atuais continuam funcionando. Nenhum cadastro foi transferido automaticamente.',
                ),
                TextButton(
                  onPressed: () => setState(() {
                    readiness = service.enabled();
                  }),
                  child: const Text('Verificar ativação'),
                ),
              ],
            ),
          ),
        );
      }
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AdminPageHeader(
            title: 'Terminais e linhas',
            eyebrow: 'Planejamento • estrutura operacional',
            subtitle:
                'Terminal → linhas → percursos → escalas. Organize o atendimento e os recursos de cada terminal.',
            actions: [
              FilledButton.icon(
                onPressed: form,
                icon: const Icon(Icons.add),
                label: const Text('Novo terminal'),
              ),
            ],
          ),
          const AdminNotice(
            'Selecione um terminal para conferir as linhas, editar o cadastro ou vincular os recursos da operação.',
            icon: Icons.hub_outlined,
          ),
          const SizedBox(height: 16),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: service.db.collection('terminais').snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Text('Não foi possível consultar os terminais.');
              }
              if (!snapshot.hasData) return const LinearProgressIndicator();
              final terminals = snapshot.data!.docs
                  .where((d) => d.data()['ativo'] == true)
                  .toList();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (terminals.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'Nenhum terminal cadastrado. Os cadastros antigos permanecem sem terminal.',
                      ),
                    ),
                  LayoutBuilder(
                    builder: (context, size) {
                      final width = size.maxWidth >= 1000
                          ? (size.maxWidth - 24) / 3
                          : size.maxWidth >= 650
                          ? (size.maxWidth - 12) / 2
                          : size.maxWidth;
                      return Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          for (final t in terminals)
                            SizedBox(
                              width: width,
                              child: Card(
                                color: terminalId == t.id
                                    ? Theme.of(context).colorScheme.primary
                                          .withValues(alpha: .1)
                                    : null,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                  child: ListTile(
                                    selected: terminalId == t.id,
                                    leading: const Icon(Icons.hub_outlined),
                                    title: Text(
                                      t.data()['nome'].toString(),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    subtitle: Text('Código: ${t.id}'),
                                    onTap: () => setState(() {
                                      terminalId = t.id;
                                      lineSearch = '';
                                    }),
                                    trailing: IconButton(
                                      tooltip: 'Editar terminal',
                                      icon: const Icon(Icons.edit_outlined),
                                      onPressed: () =>
                                          form(id: t.id, initial: t.data()),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  if (terminalId != null) ...[
                    const SizedBox(height: 20),
                    AdminSurface(
                      title: 'Linhas do terminal selecionado',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: _terminalDetails(),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ],
      );
    },
  );
  List<Widget> _terminalDetails() => [
    Align(
      alignment: Alignment.centerLeft,
      child: OutlinedButton.icon(
        onPressed: bindResources,
        icon: const Icon(Icons.link),
        label: const Text('Vincular motorista e caminhão'),
      ),
    ),
    const SizedBox(height: 16),
    Align(
      alignment: Alignment.centerLeft,
      child: FilledButton.icon(
        onPressed: () => form(line: true),
        icon: const Icon(Icons.route_outlined),
        label: const Text('Nova linha neste terminal'),
      ),
    ),
    const SizedBox(height: 16),
    TextField(
      key: ValueKey(terminalId),
      onChanged: (v) => setState(() => lineSearch = v),
      decoration: const InputDecoration(
        prefixIcon: Icon(Icons.search),
        hintText: 'Buscar código ou nome da linha',
      ),
    ),
    const SizedBox(height: 12),
    StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: service.db
          .collection('linhas')
          .where('terminalId', isEqualTo: terminalId)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Text('Não foi possível consultar as linhas.');
        }
        if (!snapshot.hasData) return const LinearProgressIndicator();
        if (snapshot.data!.docs.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Nenhuma linha neste terminal.'),
          );
        }
        final filtered = snapshot.data!.docs
            .where(
              (l) => '${l.id} ${l.data()['codigo']} ${l.data()['nome']}'
                  .toLowerCase()
                  .contains(lineSearch.trim().toLowerCase()),
            )
            .toList();
        return Column(
          children: [
            if (filtered.isEmpty)
              const Text('Nenhuma linha encontrada para esta busca.'),
            for (final l in filtered)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.route_outlined),
                  title: Text('${l.data()['codigo']} • ${l.data()['nome']}'),
                  subtitle: Text(
                    '${(l.data()['percursosIds'] as List? ?? []).length} percurso(s) vinculado(s) • ${l.data()['ativo'] == true ? 'Linha ativa' : 'Linha inativa'}',
                  ),
                  trailing: Wrap(
                    children: [
                      IconButton(
                        tooltip: 'Simular percurso de teste',
                        icon: const Icon(Icons.play_circle_outline),
                        onPressed: l.data()['ativo'] == true
                            ? () => simulateLine(l.id)
                            : null,
                      ),
                      IconButton(
                        tooltip: 'Editar linha',
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () =>
                            form(line: true, id: l.id, initial: l.data()),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    ),
  ];
}

class _TerminalForm extends StatefulWidget {
  const _TerminalForm({
    required this.line,
    required this.service,
    required this.terminalId,
    required this.initial,
    required this.edit,
    required this.courses,
  });
  final bool line, edit;
  final AdminTerminalService service;
  final String? terminalId;
  final Map<String, dynamic>? initial;
  final Map<String, String> courses;
  @override
  State<_TerminalForm> createState() => _TerminalFormState();
}

class _TerminalFormState extends State<_TerminalForm> {
  late final name = TextEditingController(
    text: widget.initial?['nome'] as String?,
  );
  late final code = TextEditingController(
    text: widget.initial?['codigo'] as String?,
  );
  late final selected = List<String>.from(
    widget.initial?['percursosIds'] ?? [],
  );
  String? next, error;
  bool busy = false;
  @override
  void dispose() {
    name.dispose();
    code.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (busy) return;
    try {
      final terminal = widget.line
          ? null
          : CollectionTerminal(name: name.text, code: code.text);
      final line = widget.line
          ? CollectionLine(
              terminalId: widget.terminalId!,
              name: name.text,
              code: code.text,
              courseIds: selected,
            )
          : null;
      setState(() {
        busy = true;
        error = null;
      });
      if (!await confirmAdminAction(
        context,
        title: widget.line ? 'Confirmar linha' : 'Confirmar terminal',
        detail:
            'O cadastro será salvo na estrutura de terminais. As escalas atuais serão preservadas.',
      )) {
        return;
      }
      if (!mounted) return;
      if (line != null) {
        await widget.service.saveLine(line, edit: widget.edit);
      } else {
        await widget.service.saveTerminal(terminal!, edit: widget.edit);
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          error = e is FormatException
              ? e.message
              : e is StateError
              ? e.message.toString()
              : 'Não foi possível salvar. Confira a conexão e as permissões.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      '${widget.edit ? 'Editar' : 'Novo'} ${widget.line ? 'linha' : 'terminal'}',
    ),
    content: SizedBox(
      width: 540,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              enabled: !busy,
              maxLength: 100,
              decoration: const InputDecoration(labelText: 'Nome'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: code,
              enabled: !busy && !widget.edit,
              maxLength: 30,
              decoration: const InputDecoration(
                labelText: 'Código',
                helperText:
                    'Ex.: TERMINAL-01 ou LINHA-02. O código fica fixo após salvar.',
              ),
            ),
            if (widget.line) ...[
              const SizedBox(height: 16),
              const Text(
                'Adicione de 1 a 8 percursos, na ordem em que o caminhão deve atendê-los. A quantidade de ruas depende dos percursos cadastrados.',
              ),
              DropdownButtonFormField<String>(
                key: ValueKey(selected.join('|')),
                initialValue: next,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Adicionar percurso',
                ),
                items: [
                  for (final entry in widget.courses.entries)
                    if (!selected.contains(entry.key))
                      DropdownMenuItem(
                        value: entry.key,
                        child: Text(entry.value),
                      ),
                ],
                onChanged: busy
                    ? null
                    : (value) => setState(() {
                        next = value;
                      }),
              ),
              TextButton.icon(
                onPressed: busy || next == null || selected.length >= 8
                    ? null
                    : () => setState(() {
                        selected.add(next!);
                        next = null;
                      }),
                icon: const Icon(Icons.add),
                label: const Text('Adicionar à sequência'),
              ),
              for (var i = 0; i < selected.length; i++)
                ListTile(
                  title: Text(
                    '${i + 1}. ${widget.courses[selected[i]] ?? 'Percurso indisponível'}',
                  ),
                  trailing: IconButton(
                    onPressed: busy
                        ? null
                        : () => setState(() {
                            selected.removeAt(i);
                          }),
                    icon: const Icon(Icons.close),
                    tooltip: 'Remover da sequência',
                  ),
                ),
            ],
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
        onPressed: busy ? null : () => Navigator.pop(context),
        child: const Text('Voltar'),
      ),
      FilledButton(
        onPressed: busy ? null : save,
        child: Text(busy ? 'Salvando…' : 'Confirmar e salvar'),
      ),
    ],
  );
}
