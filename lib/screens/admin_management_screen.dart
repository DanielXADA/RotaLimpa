import 'admin_driver_form.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../services/admin_management_service.dart';
import 'admin_confirmation_dialog.dart';

class AdminManagementScreen extends StatefulWidget {
  const AdminManagementScreen({super.key, this.embedded = false});
  final bool embedded;
  @override
  State<AdminManagementScreen> createState() => _AdminManagementScreenState();
}

class _AdminManagementScreenState extends State<AdminManagementScreen> {
  static const labels = [
    'Veículos',
    'Motoristas',
    'Percursos',
    'Escalas',
    'Cronogramas',
  ];
  String collection = adminManagedCollections.first;
  bool busy = false, archived = false;
  Future<void> act(String id, {bool cancel = false}) async {
    if (busy) return;
    if (!await confirmAdminAction(
          context,
          title: cancel
              ? 'Cancelar escala'
              : archived
              ? 'Restaurar cadastro'
              : 'Arquivar cadastro',
          detail: cancel
              ? 'A escala sairá das ofertas e a atribuição será liberada, preservando o histórico. Finalize o acompanhamento, inclusive pausado, antes de cancelar.'
              : archived
              ? 'O cadastro será restaurado. Cronogramas e percursos precisarão de nova publicação ou liberação.'
              : 'O cadastro será retirado de uso, preservando o histórico. Cadastros em uso não poderão ser arquivados.',
        ) ||
        !mounted) {
      return;
    }
    setState(() => busy = true);
    try {
      final service = AdminManagementService();
      if (cancel) {
        await service.cancelScale(id);
      } else {
        await service.archive(collection, id, restore: archived);
      }
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Alteração confirmada.')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is StateError
                  ? e.message.toString()
                  : 'Não foi possível concluir. Confira a conexão e as permissões.',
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
    Query<Map<String, dynamic>> query = FirebaseFirestore.instance.collection(
      collection,
    );
    if (collection == 'usuarios') {
      query = query.where('tipo', isEqualTo: 'motorista');
    }
    return Scaffold(
      appBar: widget.embedded
          ? null
          : AppBar(title: const Text('Arquivo e cancelamentos')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              spacing: 12,
              children: [
                DropdownButton<String>(
                  value: collection,
                  items: List.generate(
                    labels.length,
                    (i) => DropdownMenuItem(
                      value: adminManagedCollections[i],
                      child: Text(labels[i]),
                    ),
                  ),
                  onChanged: busy
                      ? null
                      : (v) => setState(() => collection = v!),
                ),
                FilterChip(
                  label: const Text('Mostrar arquivados'),
                  selected: archived,
                  onSelected: busy ? null : (v) => setState(() => archived = v),
                ),
              ],
            ),
          ),
          if (!widget.embedded && collection == 'usuarios' && !archived)
            FilledButton.icon(
              onPressed: busy
                  ? null
                  : () => showDialog<void>(
                      context: context,
                      builder: (_) => const AdminDriverForm(),
                    ),
              icon: const Icon(Icons.person_add_outlined),
              label: const Text('Novo motorista'),
            ),
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Remover significa arquivar. O histórico é preservado e a restauração não publica cronogramas nem ativa escalas.',
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              key: ValueKey(collection),
              stream: query.snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(
                    child: Text('Não foi possível consultar os cadastros.'),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snapshot.data!.docs
                    .where((d) => (d.data()['arquivado'] == true) == archived)
                    .toList();
                if (docs.isEmpty) {
                  return const Center(
                    child: Text('Nenhum cadastro nesta seleção.'),
                  );
                }
                return ListView(
                  children: docs.map((d) {
                    final data = d.data();
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${data['nome'] ?? data['bairro'] ?? data['motorista'] ?? d.id}',
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${data['status'] ?? (data['publicado'] == true ? 'Publicado' : 'Cadastro')}',
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                children: [
                                  if (!archived && collection == 'usuarios')
                                    IconButton(
                                      tooltip: 'Editar motorista',
                                      icon: const Icon(Icons.edit_outlined),
                                      onPressed: busy
                                          ? null
                                          : () => showDialog<void>(
                                              context: context,
                                              builder: (_) => AdminDriverForm(
                                                id: d.id,
                                                data: data,
                                              ),
                                            ),
                                    ),
                                  if (!archived &&
                                      collection == 'escalas' &&
                                      (data['status'] == 'Ativa' ||
                                          (data['status'] == 'Disponível' &&
                                              data['modoAtribuicao'] ==
                                                  'reivindicacao')))
                                    TextButton(
                                      onPressed: busy
                                          ? null
                                          : () => act(d.id, cancel: true),
                                      child: const Text('Cancelar escala'),
                                    ),
                                  TextButton(
                                    onPressed: busy ? null : () => act(d.id),
                                    child: Text(
                                      archived ? 'Restaurar' : 'Arquivar',
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
