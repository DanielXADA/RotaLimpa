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

class AdminCourseScreen extends StatelessWidget {
  const AdminCourseScreen({super.key});
  @override
  Widget build(
    BuildContext context,
  ) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
    stream: FirebaseFirestore.instance.collection('percursos').snapshots(),
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const Center(
          child: Text('Não foi possível consultar os percursos.'),
        );
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      return ListView(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AdminMapCourseScreen()),
              ),
              icon: const Icon(Icons.edit_location_alt),
              label: const Text('Desenhar percurso no mapa'),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const AdminNeighborhoodCourseScreen(),
                ),
              ),
              icon: const Icon(Icons.route),
              label: const Text('Gerar percurso por bairros'),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const AdminFleetPlansScreen(),
                ),
              ),
              icon: const Icon(Icons.local_shipping),
              label: const Text('Planos da frota'),
            ),
          ),
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Revise os percursos antes de liberar uma escala. O desenho auxilia a conferência e não confirma condições das vias.',
            ),
          ),
          ...snapshot.data!.docs
              .where((doc) => doc.data()['arquivado'] != true)
              .map((doc) {
                final data = doc.data();
                return Card(
                  child: ListTile(
                    title: Text((data['bairro'] ?? 'Percurso').toString()),
                    subtitle: Text(
                      data['liberadoOperacao'] == true
                          ? 'Liberado para novas escalas'
                          : 'Liberação operacional pendente',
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
                                  content: Text('Desenho de teste incompleto.'),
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
                              builder: (_) => AdminCollectionAlertReviewScreen(
                                courseId: doc.id,
                                course: data,
                              ),
                            ),
                          );
                        } else if (action == 'review') {
                          await showDialog<void>(
                            context: context,
                            builder: (_) => CourseReviewDialog(doc.id, data),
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
                );
              }),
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
