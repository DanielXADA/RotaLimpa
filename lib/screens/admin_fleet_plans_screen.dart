import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../models/fleet_plan_draft.dart';
import 'admin_map_course_screen.dart';

class AdminFleetPlansScreen extends StatelessWidget {
  const AdminFleetPlansScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Planos da frota')),
    body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('planos_frota').snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: Text(
              'Não foi possível consultar os planos. A publicação das regras de planos da frota precisa estar concluída.',
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snapshot.data!.docs.toList()
          ..sort(
            (a, b) =>
                ((b.data()['criadoEm'] as Timestamp?)?.millisecondsSinceEpoch ??
                        0)
                    .compareTo(
                      (a.data()['criadoEm'] as Timestamp?)
                              ?.millisecondsSinceEpoch ??
                          0,
                    ),
          );
        if (docs.isEmpty) {
          return const Center(
            child: Text(
              'Gere uma proposta por bairros e salve o plano completo.',
            ),
          );
        }
        return ListView(
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Rascunhos preservados para revisão. Os veículos numerados ainda precisam de atribuição; salvar o plano não ativa escalas ou alertas.',
              ),
            ),
            for (final doc in docs)
              ExpansionTile(
                title: Text(doc.data()['nome'].toString()),
                subtitle: Text(
                  '${(doc.data()['setores'] as List).length} veículos • ${doc.data()['quantidadeEtapas']} etapas • Rascunho',
                ),
                children: [
                  for (final sector in doc.data()['setores'] as List) ...[
                    ListTile(
                      title: Text('Veículo ${sector['numero']}'),
                      subtitle: Text(
                        '${((sector['metros'] as num) / 1000).toStringAsFixed(1)} km • ${(sector['trechosColeta'] as List).length} trechos de coleta',
                      ),
                    ),
                    for (final id in sector['etapasIds'] as List)
                      ListTile(
                        title: Text('Etapa ${id.toString().split('_e').last}'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () async {
                          try {
                            final stage = await doc.reference
                                .collection('etapas')
                                .doc(id as String)
                                .get();
                            if (!stage.exists) {
                              throw const FormatException(
                                'Etapa indisponível.',
                              );
                            }
                            final course = FleetPlanDraft.readStage(
                              stage.data()!,
                            );
                            if (!context.mounted) return;
                            await Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    AdminMapCourseScreen(course: course),
                              ),
                            );
                          } catch (_) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Não foi possível abrir esta etapa.',
                                  ),
                                ),
                              );
                            }
                          }
                        },
                      ),
                  ],
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'Abrir uma etapa permite revisar e salvar uma cópia como percurso. O plano original é preservado; alterações precisam de nova conferência da cobertura.',
                    ),
                  ),
                ],
              ),
          ],
        );
      },
    ),
  );
}
