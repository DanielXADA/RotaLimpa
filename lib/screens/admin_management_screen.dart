import '../widgets/admin_design.dart';
import '../widgets/admin_quick_navigation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../services/admin_management_service.dart';
import '../services/admin_trash_service.dart';
import '../widgets/admin_trash_button.dart';
import 'admin_confirmation_dialog.dart';

class AdminManagementScreen extends StatefulWidget {
  const AdminManagementScreen({
    super.key,
    this.embedded = false,
    this.firestore,
  });
  final bool embedded;
  final FirebaseFirestore? firestore;
  @override
  State<AdminManagementScreen> createState() => _AdminManagementScreenState();
}

class _AdminManagementScreenState extends State<AdminManagementScreen> {
  static const labels = [
    'Caminhões',
    'Motoristas',
    'Percursos',
    'Escalas',
    'Cronogramas',
  ];
  String collection = adminManagedCollections.first;
  bool busy = false, archived = true;
  String search = '';
  Future<void> act(String id, String name, {bool permanent = false}) async {
    if (busy) return;
    if (!await confirmAdminAction(
          context,
          title: permanent ? 'Excluir definitivamente' : 'Restaurar cadastro',
          detail: permanent
              ? '“$name” será removido do banco de dados e não poderá ser restaurado. Para motoristas, o login e as credenciais também serão removidos. Auditorias e históricos operacionais globais são preservados.'
              : '“$name” voltará à lista de uso. Escalas não serão ativadas, e cronogramas e percursos precisarão ser publicados ou liberados novamente.',
          confirmationText: permanent ? name : null,
        ) ||
        !mounted) {
      return;
    }
    setState(() => busy = true);
    try {
      if (permanent) {
        await AdminTrashService().permanentlyDelete(collection, id);
      } else {
        await AdminManagementService().archive(collection, id, restore: true);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              permanent
                  ? 'Exclusão definitiva confirmada.'
                  : 'Cadastro restaurado sem reativar atribuições.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is StateError
                  ? e.message.toString()
                  : 'Não foi possível confirmar a operação. Atualize a Lixeira para conferir ou retomar.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final db = widget.firestore ?? FirebaseFirestore.instance;
    Query<Map<String, dynamic>> query = db.collection(collection);
    if (collection == 'usuarios') {
      query = query.where('tipo', isEqualTo: 'motorista');
    }
    return Scaffold(
      appBar: widget.embedded ? null : AppBar(title: const Text('Lixeira')),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const AdminPageHeader(
                    title: 'Lixeira',
                    eyebrow: 'Administração • recuperação de registros',
                    subtitle:
                        'Restaure cadastros ou conclua uma exclusão definitiva com as confirmações de segurança.',
                  ),
                  const AdminNotice(
                    'Nenhum registro é apagado automaticamente. Restaurar não reativa escalas nem republica cronogramas.',
                    icon: Icons.restore_outlined,
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: 240,
                        child: DropdownButton<String>(
                          isExpanded: true,
                          value: collection,
                          items: List.generate(
                            labels.length,
                            (i) => DropdownMenuItem(
                              value: adminManagedCollections[i],
                              child: Text(
                                labels[i],
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          onChanged: busy
                              ? null
                              : (v) => setState(() => collection = v!),
                        ),
                      ),
                      ChoiceChip(
                        label: const Text('Na Lixeira'),
                        selected: archived,
                        onSelected: busy
                            ? null
                            : (_) => setState(() => archived = true),
                      ),
                      ChoiceChip(
                        label: const Text('Em uso'),
                        selected: !archived,
                        onSelected: busy
                            ? null
                            : (_) => setState(() => archived = false),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    onChanged: (v) => setState(() => search = v),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'Buscar nome ou identificador nesta categoria',
                    ),
                  ),
                  if (!archived)
                    const Text(
                      'Prefira excluir na tela do próprio cadastro. Esta consulta também permite retirar cronogramas antigos e outros registros da lista de uso.',
                    ),
                ],
              ),
            ),
          ),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            key: ValueKey(collection),
            stream: query.snapshots(),
            builder: (context, records) {
              if (records.hasError) {
                return const SliverToBoxAdapter(
                  child: Center(
                    child: Text('Não foi possível consultar os cadastros.'),
                  ),
                );
              }
              if (!records.hasData) {
                return const SliverToBoxAdapter(
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final docs = records.data!.docs
                  .where((d) => (d.data()['arquivado'] == true) == archived)
                  .where(
                    (d) => adminSearchText(
                      '${d.id} ${AdminTrashCard.nameOf(d.id, d.data())}',
                    ).contains(adminSearchText(search)),
                  )
                  .toList();
              if (docs.isEmpty) {
                return SliverToBoxAdapter(
                  child: Center(
                    child: Text(
                      archived
                          ? 'Lixeira vazia nesta categoria.'
                          : 'Nenhum cadastro em uso nesta categoria.',
                    ),
                  ),
                );
              }
              return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: db.collection('exclusoes_administrativas').snapshots(),
                builder: (context, jobs) {
                  if (jobs.hasError) {
                    return const SliverToBoxAdapter(
                      child: Center(
                        child: Text(
                          'Não foi possível consultar exclusões pendentes. Reabra a Lixeira para continuar.',
                        ),
                      ),
                    );
                  }
                  if (!jobs.hasData) {
                    return const SliverToBoxAdapter(
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final phases = {
                    for (final d in jobs.data!.docs) d.id: d.data()['fase'],
                  };
                  return SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            '${docs.length} registro(s) ${archived ? 'na Lixeira' : 'em uso'} nesta categoria e busca.',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        for (final d in docs)
                          AdminTrashCard(
                            data: d.data(),
                            id: d.id,
                            archived: archived,
                            busy: busy,
                            pending:
                                phases[AdminTrashService.key(
                                      collection,
                                      d.id,
                                    )] !=
                                    null &&
                                phases[AdminTrashService.key(
                                      collection,
                                      d.id,
                                    )] !=
                                    'concluida',
                            onRestore: () => act(
                              d.id,
                              AdminTrashCard.nameOf(d.id, d.data()),
                            ),
                            onPurge: () => act(
                              d.id,
                              AdminTrashCard.nameOf(d.id, d.data()),
                              permanent: true,
                            ),
                            deleteButton: AdminTrashButton(
                              collection: collection,
                              id: d.id,
                              name: AdminTrashCard.nameOf(d.id, d.data()),
                            ),
                          ),
                      ]),
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}

class AdminTrashCard extends StatelessWidget {
  const AdminTrashCard({
    super.key,
    required this.data,
    required this.id,
    required this.archived,
    required this.pending,
    required this.busy,
    required this.onRestore,
    required this.onPurge,
    required this.deleteButton,
  });
  final Map<String, dynamic> data;
  final String id;
  final bool archived, pending, busy;
  final VoidCallback onRestore, onPurge;
  final Widget deleteButton;
  static String nameOf(String id, Map<String, dynamic> data) {
    for (final field in ['nome', 'bairro', 'linhaNome', 'motorista']) {
      final name = data[field]?.toString().trim() ?? '';
      if (name.isNotEmpty) return name;
    }
    return id;
  }

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                pending
                    ? Icons.pending_actions
                    : archived
                    ? Icons.delete_outline
                    : Icons.inventory_2_outlined,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  nameOf(id, data),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            pending
                ? 'Exclusão definitiva pendente • restauração bloqueada'
                : archived
                ? 'Na Lixeira • pode ser restaurado'
                : '${data['status'] ?? 'Cadastro em uso'}',
          ),
          if (pending)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Retome a exclusão. Se o login já foi removido e houve falha de confirmação, solicite conclusão assistida.',
              ),
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: archived
                ? [
                    OutlinedButton.icon(
                      onPressed: busy || pending ? null : onRestore,
                      icon: const Icon(Icons.restore_from_trash_outlined),
                      label: const Text('Restaurar'),
                    ),
                    TextButton.icon(
                      onPressed: busy ? null : onPurge,
                      style: TextButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.error,
                      ),
                      icon: const Icon(Icons.delete_forever_outlined),
                      label: Text(
                        pending
                            ? 'Retomar exclusão'
                            : 'Excluir definitivamente',
                      ),
                    ),
                  ]
                : [deleteButton],
          ),
        ],
      ),
    ),
  );
}
