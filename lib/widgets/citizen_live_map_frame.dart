import 'package:flutter/material.dart';
import '../utils/app_colors.dart';

class CitizenLiveMapFrame extends StatelessWidget {
  const CitizenLiveMapFrame({
    super.key,
    required this.map,
    required this.line,
    required this.updatedAt,
    required this.onPoint,
    required this.onTruck,
  });
  final Widget map;
  final String line;
  final DateTime updatedAt;
  final VoidCallback onPoint, onTruck;
  @override
  Widget build(BuildContext context) {
    final time = updatedAt.toLocal();
    return LayoutBuilder(
      builder: (context, size) => Column(
        children: [
          Expanded(child: map),
          SizedBox(
            height: (size.maxHeight * .28).clamp(110.0, 210.0),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    line,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Última atualização: ${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}:${time.second.toString().padLeft(2, '0')}',
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      const Text(
                        '🟢 Caminhão   🔵 Seu ponto   🟠 Percurso',
                        style: TextStyle(fontSize: 12),
                      ),
                      OutlinedButton.icon(
                        onPressed: onTruck,
                        icon: const Icon(
                          Icons.local_shipping_outlined,
                          color: AppColors.operationalGreenDark,
                        ),
                        label: const Text('Caminhão'),
                      ),
                      OutlinedButton.icon(
                        onPressed: onPoint,
                        icon: const Icon(Icons.place_outlined),
                        label: const Text('Meu ponto'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
