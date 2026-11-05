import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../models/map_test_course.dart';
import '../utils/app_colors.dart';
import 'admin_design.dart';

/// Geometry summary, not a travel-time estimate or operational approval.
class AdminCourseSummary extends StatelessWidget {
  const AdminCourseSummary({
    super.key,
    required this.points,
    required this.reviewed,
    required this.saved,
    this.streets = const [],
  });
  final List<LatLng> points;
  final bool reviewed, saved;
  final List<String> streets;
  @override
  Widget build(BuildContext context) {
    var meters = 0.0;
    for (var i = 1; i < points.length; i++) {
      final distance = MapTestCourse.meters(points[i - 1], points[i]);
      if (distance.isFinite) meters += distance;
    }
    final names = streets.where((s) => s.trim().isNotEmpty).toSet().toList();
    return AdminSurface(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              AdminStatusBadge(
                '${points.length} pontos',
                icon: Icons.pin_drop_outlined,
              ),
              AdminStatusBadge(
                '${(meters / 1000).toStringAsFixed(2)} km de traçado',
                icon: Icons.route_outlined,
              ),
              AdminStatusBadge(
                saved
                    ? 'Versão salva'
                    : reviewed
                    ? 'Conferido no editor'
                    : 'Em desenho',
                color: saved
                    ? AppColors.operationalGreenDark
                    : AppColors.blueDark,
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Desenhar → conferir acesso e sentido → salvar → revisar alertas e liberar.',
            style: TextStyle(fontSize: 12),
          ),
          if (names.isNotEmpty)
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text('${names.length} rua(s) sugerida(s)'),
              subtitle: const Text(
                'Sugestões do mapa; confira os nomes e os trechos.',
              ),
              children: [
                for (var i = 0; i < names.length; i++)
                  ListTile(
                    dense: true,
                    leading: Text('${i + 1}'),
                    title: Text(names[i]),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
