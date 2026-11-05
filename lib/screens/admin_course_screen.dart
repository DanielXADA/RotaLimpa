import '../widgets/admin_design.dart';
import '../widgets/admin_quick_navigation.dart';
import '../utils/app_colors.dart';
import 'admin_neighborhood_course_screen.dart';
import 'admin_fleet_plans_screen.dart';
import 'admin_collection_alert_review_screen.dart';
import 'admin_confirmation_dialog.dart';
import 'admin_map_course_screen.dart';
import '../models/map_test_course.dart';
import 'dart:math' as math;
import '../services/admin_operation_service.dart';
import '../widgets/admin_trash_button.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../models/schedule_definition.dart';

class AdminCourseScreen extends StatefulWidget {
  const AdminCourseScreen({super.key, this.firestore});
  final FirebaseFirestore? firestore;
  @override
  State<AdminCourseScreen> createState() => _AdminCourseScreenState();
}

class _AdminCourseScreenState extends State<AdminCourseScreen> {
  String query = '', status = 'Todos';
  late final courses = (widget.firestore ?? FirebaseFirestore.instance)
      .collection('percursos')
      .snapshots();
  @override
  Widget build(
    BuildContext context,
  ) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
    stream: courses,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const AdminEmptyState(
          title: 'Não foi possível consultar os percursos.',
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
      final filtered = all
          .where(
            (d) => adminSearchText(
              '${d.id} ${d.data()['bairro'] ?? ''} ${d.data()['terminalId'] ?? ''}',
            ).contains(adminSearchText(query)),
          )
          .where(
            (d) =>
                status == 'Todos' ||
                (status == 'Liberados'
                    ? d.data()['liberadoOperacao'] == true
                    : status == 'Testes'
                    ? d.data()['somenteTeste'] == true
                    : d.data()['liberadoOperacao'] != true),
          )
          .toList();
      void open(Widget page) =>
          Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
      return ListView(
        children: [
          const AdminPageHeader(
            title: 'Percursos',
            eyebrow: 'Planejamento • malha de coleta',
            subtitle:
                'Desenhe, organize e revise os trechos antes de liberar a operação.',
          ),
          LayoutBuilder(
            builder: (context, size) => Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final mode in [
                  (
                    Icons.edit_location_alt_outlined,
                    'Desenhar no mapa',
                    'Marque os pontos e ajuste às ruas.',
                    () => open(const AdminMapCourseScreen()),
                  ),
                  (
                    Icons.map_outlined,
                    'Gerar por bairros',
                    'Consulte as ruas e revise a cobertura.',
                    () => open(const AdminNeighborhoodCourseScreen()),
                  ),
                  (
                    Icons.account_tree_outlined,
                    'Planos da frota',
                    'Confira a distribuição entre caminhões.',
                    () => open(const AdminFleetPlansScreen()),
                  ),
                ])
                  SizedBox(
                    width: size.maxWidth >= 850
                        ? (size.maxWidth - 24) / 3
                        : size.maxWidth,
                    child: Card(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: mode.$4,
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                mode.$1,
                                color: AppColors.operationalGreenDark,
                              ),
                              const SizedBox(height: 14),
                              Text(
                                mode.$2,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(mode.$3),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          TextField(
            onChanged: (v) => setState(() => query = v),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Buscar nome, código ou terminal do percurso',
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final label in [
                'Todos',
                'Liberados',
                'Em revisão',
                'Testes',
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: status == label,
                  onSelected: (_) => setState(() => status = label),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text('${filtered.length} de ${all.length} percursos'),
          const SizedBox(height: 12),
          if (filtered.isEmpty)
            const AdminEmptyState(
              title: 'Nenhum percurso encontrado',
              detail:
                  'Ajuste os filtros ou escolha uma forma de criar percurso.',
              icon: Icons.route_outlined,
            ),
          for (final doc in filtered)
            Builder(
              builder: (context) {
                final data = doc.data();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: ListTile(
                        leading: const Icon(
                          Icons.route_outlined,
                          color: AppColors.operationalGreenDark,
                        ),
                        title: Text(
                          (data['bairro'] ?? 'Percurso').toString(),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                doc.id,
                                style: const TextStyle(fontSize: 12),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  AdminStatusBadge(
                                    data['liberadoOperacao'] == true
                                        ? 'Liberado para novas escalas'
                                        : 'Liberação operacional pendente',
                                    color: data['liberadoOperacao'] == true
                                        ? AppColors.operationalGreenDark
                                        : AppColors.blueDark,
                                  ),
                                  if (data['somenteTeste'] == true)
                                    const AdminStatusBadge(
                                      'Teste controlado',
                                      color: Color(0xFF915000),
                                      icon: Icons.science_outlined,
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        onTap: data['somenteTeste'] == true
                            ? () {
                                try {
                                  final course = MapTestCourse.fromMap(data);
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => AdminMapCourseScreen(
                                        courseId: doc.id,
                                        course: course,
                                      ),
                                    ),
                                  );
                                } catch (_) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Desenho de teste incompleto.',
                                      ),
                                    ),
                                  );
                                }
                              }
                            : null,
                        trailing: PopupMenuButton<String>(
                          tooltip: 'Ações do percurso',
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'alerts',
                              child: Text('Alertas reais'),
                            ),
                            PopupMenuItem(
                              value: 'review',
                              child: Text('Revisar percurso'),
                            ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text('Excluir — enviar à Lixeira'),
                            ),
                          ],
                          onSelected: (action) async {
                            if (action == 'alerts') {
                              await Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      AdminCollectionAlertReviewScreen(
                                        courseId: doc.id,
                                        course: data,
                                      ),
                                ),
                              );
                            } else if (action == 'review') {
                              await showDialog<void>(
                                context: context,
                                builder: (_) =>
                                    CourseReviewDialog(doc.id, data),
                              );
                            } else {
                              await sendRecordToTrash(
                                context,
                                collection: 'percursos',
                                id: doc.id,
                                name: (data['bairro'] ?? 'Percurso').toString(),
                              );
                            }
                          },
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          const SizedBox(height: 12),
          const AdminNotice(
            'Revise geometria, sentido e condições de acesso antes de liberar uma escala. A sugestão de ruas não homologa o acesso do caminhão.',
          ),
        ],
      );
    },
  );
}

class CourseReviewDialog extends StatefulWidget {
  const CourseReviewDialog(
    this.id,
    this.data, {
    super.key,
    this.onRelease,
    this.confirmRelease,
  });
  final Future<void> Function(String, NeighborhoodCourse)? onRelease;
  final Future<bool> Function()? confirmRelease;
  final String id;
  final Map<String, dynamic> data;
  @override
  State<CourseReviewDialog> createState() => CourseReviewDialogState();
}

class CourseReviewDialogState extends State<CourseReviewDialog> {
  bool checked = false, busy = false;
  String? error;
  @override
  Widget build(BuildContext context) {
    NeighborhoodCourse course;
    try {
      course = NeighborhoodCourse.fromMap(widget.id, widget.data);
    } catch (_) {
      return AlertDialog(
        title: const Text('Percurso precisa de revisão'),
        content: const Text(
          'Geometria incompleta ou inválida. Não é possível liberar este percurso.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fechar'),
          ),
        ],
      );
    }
    final distinct =
        course.pontos
            .map((p) => (p['latitude'], p['longitude']))
            .toSet()
            .length >=
        2;
    Future<void> save() async {
      final confirmed =
          await (widget.confirmRelease?.call() ??
              confirmAdminAction(
                context,
                title: 'Liberar percurso',
                detail:
                    'O percurso revisado poderá ser atribuído aos caminhões.',
              ));
      if (!confirmed || !mounted) return;
      setState(() => busy = true);
      try {
        await (widget.onRelease ?? AdminOperationService().releaseCourse)(
          widget.id,
          course,
        );
        if (context.mounted) {
          Navigator.pop(context);
        }
      } catch (e) {
        if (mounted) {
          setState(
            () => error = e is StateError
                ? e.message.toString()
                : 'Não foi possível salvar a revisão.',
          );
        }
      } finally {
        if (mounted) {
          setState(() => busy = false);
        }
      }
    }

    return AlertDialog(
      title: Text('Revisar ${course.bairro}'),
      content: SizedBox(
        width: 600,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Tempo estimado cadastrado: ${course.tempoEstimado}'),
              Text('${course.pontos.length} pontos no percurso'),
              if (distinct)
                SizedBox(
                  height: 230,
                  child: CustomPaint(painter: _CoursePainter(course.pontos)),
                ),
              const Text(
                'Desenho do percurso cadastrado. Confira sentido das vias, conversões, cobertura e compatibilidade com o caminhão antes de liberar.',
              ),
              CheckboxListTile(
                value: checked,
                onChanged: busy || !distinct
                    ? null
                    : (v) => setState(() => checked = v!),
                title: const Text(
                  'Confirmo que este percurso foi conferido para a operação',
                ),
              ),
              if (!distinct)
                const Text(
                  'O percurso precisa de pontos distintos para representar um trajeto.',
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
          onPressed: busy ? null : () => Navigator.pop(context),
          child: const Text('Voltar'),
        ),
        FilledButton(
          onPressed: busy || !checked || !distinct ? null : save,
          child: const Text('Liberar para escala'),
        ),
      ],
    );
  }
}

class _CoursePainter extends CustomPainter {
  _CoursePainter(this.points);
  final List<Map<String, dynamic>> points;
  @override
  void paint(Canvas canvas, Size size) {
    final minX = points.map((p) => p['longitude'] as double).reduce(math.min),
        maxX = points.map((p) => p['longitude'] as double).reduce(math.max),
        minY = points.map((p) => p['latitude'] as double).reduce(math.min),
        maxY = points.map((p) => p['latitude'] as double).reduce(math.max);
    final scale = math.min(
      (size.width - 32) / math.max(maxX - minX, .000001),
      (size.height - 32) / math.max(maxY - minY, .000001),
    );
    Offset project(Map<String, dynamic> p) => Offset(
      16 + ((p['longitude'] as double) - minX) * scale,
      16 + (maxY - (p['latitude'] as double)) * scale,
    );
    final path = Path()
      ..moveTo(project(points.first).dx, project(points.first).dy);
    for (final p in points.skip(1)) {
      final o = project(p);
      path.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.green.shade700
        ..strokeWidth = 4
        ..style = PaintingStyle.stroke,
    );
    canvas.drawCircle(project(points.first), 7, Paint()..color = Colors.blue);
    canvas.drawCircle(project(points.last), 6, Paint()..color = Colors.orange);
  }

  @override
  bool shouldRepaint(_CoursePainter old) => old.points != points;
}
