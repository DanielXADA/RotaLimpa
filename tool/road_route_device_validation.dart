import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:coleta_gps/features/tracking/domain/services/geo_routing_service.dart';
import 'saobras_test_route_data.dart';

void main() => runApp(const MaterialApp(home: RouteValidationScreen()));

class RouteValidationScreen extends StatefulWidget {
  const RouteValidationScreen({super.key});
  @override
  State<RouteValidationScreen> createState() => _RouteValidationState();
}

class _RouteValidationState extends State<RouteValidationScreen> {
  final service = const GeoRoutingService();
  late final List<LatLng> route = service.detalharRota(
    saobrasTestCoordinates.map((p) => LatLng(p[0], p[1])).toList(),
  );
  late List<bool> checked = List.filled(route.length, false);
  int cursor = 0, last = -1;
  double progress = 0;
  Timer? timer;
  bool passed = false, paused = false;
  String? error;
  @override
  void initState() {
    super.initState();
    start();
  }

  void start() {
    timer?.cancel();
    paused = false;
    timer = Timer.periodic(const Duration(milliseconds: 80), (t) {
      if (cursor >= route.length) {
        t.cancel();
        passed = progress == 1 && checked.every((p) => p);
        debugPrint(
          'ROAD_TEST_DEVICE:passed=$passed,progress=$progress,points=${route.length},firebaseWrites=0,gpsReal=false',
        );
        setState(() {});
        return;
      }
      final result = service.validarPontoNaRota(
        pontoAtual: route[cursor],
        rotaDetalhada: route,
        pontosConcluidosAtuais: checked,
        ultimoIndiceValidado: last,
      );
      if (result.foraDaRota ||
          result.progresso < progress ||
          result.ultimoIndiceValidado - last > 2) {
        error = 'Progresso inconsistente';
        t.cancel();
        setState(() {});
        return;
      }
      setState(() {
        checked = result.pontosConcluidos;
        last = result.ultimoIndiceValidado;
        progress = result.progresso;
        cursor++;
      });
    });
  }

  void pause() {
    timer?.cancel();
    setState(() => paused = true);
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Teste isolado — São Brás')),
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Circuito de teste • 1,03 km',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const Text(
            'Gentil Bittencourt → Barão de Mamoré → Conselheiro Furtado → José Bonifácio',
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 280,
            child: CustomPaint(painter: CircuitPainter(route, cursor)),
          ),
          const SizedBox(height: 16),
          LinearProgressIndicator(value: progress, minHeight: 10),
          const SizedBox(height: 12),
          Text(
            error ??
                (passed
                    ? 'Simulação aprovada • 100%'
                    : paused
                    ? 'Simulação pausada'
                    : 'Simulando • ${(progress * 100).round()}%'),
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          Text(
            'Pontos validados: ${checked.where((p) => p).length}/${route.length}',
          ),
          const SizedBox(height: 12),
          const Text(
            'Sem GPS real, Firebase ou gravação de coleta.\nNão é uma rota operacional.',
          ),
          const SizedBox(height: 16),
          if (!passed && error == null)
            ElevatedButton(
              onPressed: paused ? () => setState(start) : pause,
              child: Text(paused ? 'Retomar simulação' : 'Pausar simulação'),
            ),
          TextButton(
            onPressed: () {
              setState(() {
                cursor = 0;
                last = -1;
                progress = 0;
                passed = false;
                error = null;
                checked = List.filled(route.length, false);
                start();
              });
            },
            child: const Text('Repetir teste'),
          ),
        ],
      ),
    ),
  );
}

class CircuitPainter extends CustomPainter {
  final List<LatLng> route;
  final int cursor;
  CircuitPainter(this.route, this.cursor);
  @override
  void paint(Canvas canvas, Size size) {
    final xs = route.map((p) => p.longitude), ys = route.map((p) => p.latitude);
    final minX = xs.reduce(math.min),
        maxX = xs.reduce(math.max),
        minY = ys.reduce(math.min),
        maxY = ys.reduce(math.max);
    final scale = math.min(
      (size.width - 30) / (maxX - minX),
      (size.height - 30) / (maxY - minY),
    );
    Offset project(LatLng p) => Offset(
      15 + (p.longitude - minX) * scale,
      15 + (maxY - p.latitude) * scale,
    );
    final path = Path()
      ..moveTo(project(route.first).dx, project(route.first).dy);
    for (final p in route.skip(1)) {
      final o = project(p);
      path.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.green
        ..strokeWidth = 5
        ..style = PaintingStyle.stroke,
    );
    if (cursor > 0) {
      canvas.drawCircle(
        project(route[math.min(cursor - 1, route.length - 1)]),
        8,
        Paint()..color = Colors.blue,
      );
    }
  }

  @override
  bool shouldRepaint(CircuitPainter old) => old.cursor != cursor;
}
