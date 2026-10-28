import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../features/tracking/domain/services/geo_routing_service.dart';
import '../models/saobras_test_route_data.dart';

/// Simulação em memória. Não utiliza repositório, sessão ou serviço GPS.
class TestRouteScreen extends StatefulWidget {
  const TestRouteScreen({super.key});
  @override
  State<TestRouteScreen> createState() => _TestRouteScreenState();
}

class _TestRouteScreenState extends State<TestRouteScreen>
    with WidgetsBindingObserver {
  final service = const GeoRoutingService();
  late final List<LatLng> route = service.detalharRota(
    saobrasTestCoordinates.map((p) => LatLng(p[0], p[1])).toList(),
  );
  late List<bool> checked = List.filled(route.length, false);
  int cursor = 0, last = -1;
  double progress = 0;
  bool running = false, started = false, finished = false;
  Timer? timer;
  String? error;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && running) pause();
  }

  void start() {
    timer?.cancel();
    setState(() {
      running = true;
      started = true;
    });
    timer = Timer.periodic(const Duration(milliseconds: 250), (t) {
      if (cursor >= route.length) {
        t.cancel();
        setState(() {
          running = false;
          finished = progress == 1 && checked.every((p) => p);
          if (!finished) error = 'Não foi possível concluir a simulação.';
        });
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
        t.cancel();
        setState(() {
          running = false;
          error = 'Não foi possível continuar a simulação.';
        });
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
    setState(() => running = false);
  }

  void reset() {
    timer?.cancel();
    setState(() {
      running = false;
      started = false;
      finished = false;
      error = null;
      cursor = 0;
      last = -1;
      progress = 0;
      checked = List.filled(route.length, false);
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Percurso de teste')),
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Chip(
            label: Text('SIMULAÇÃO'),
            avatar: Icon(Icons.science_outlined),
          ),
          const SizedBox(height: 12),
          const Text(
            'Circuito São Brás',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const Text(
            '1,03 km • Gentil Bittencourt → Barão de Mamoré → Conselheiro Furtado → José Bonifácio',
          ),
          const SizedBox(height: 12),
          const Text(
            'Este teste não registra coleta nem altera sua escala. A posição no desenho é simulada.',
          ),
          const SizedBox(height: 16),
          Semantics(
            label: 'Desenho do circuito de teste',
            child: SizedBox(
              height: 240,
              child: CustomPaint(painter: _CircuitPainter(route, cursor)),
            ),
          ),
          const SizedBox(height: 16),
          LinearProgressIndicator(value: progress, minHeight: 8),
          const SizedBox(height: 12),
          Text(
            error ??
                (finished
                    ? 'Simulação concluída • 100%'
                    : !started
                    ? 'Pronto para simular'
                    : running
                    ? 'Simulando • ${(progress * 100).round()}%'
                    : 'Simulação pausada'),
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          Text(
            'Pontos validados: ${checked.where((p) => p).length}/${route.length}',
          ),
          const SizedBox(height: 16),
          if (!finished && error == null)
            ElevatedButton.icon(
              onPressed: running ? pause : start,
              icon: Icon(running ? Icons.pause : Icons.play_arrow),
              label: Text(
                running
                    ? 'Pausar simulação'
                    : started
                    ? 'Retomar simulação'
                    : 'Iniciar simulação',
              ),
            ),
          if (started || error != null)
            TextButton(onPressed: reset, child: const Text('Reiniciar teste')),
          const SizedBox(height: 12),
          const Text(
            'Percurso de demonstração. A utilização por caminhão depende da revisão das vias e do veículo.',
            style: TextStyle(fontSize: 13),
          ),
        ],
      ),
    ),
  );
}

class _CircuitPainter extends CustomPainter {
  final List<LatLng> route;
  final int cursor;
  _CircuitPainter(this.route, this.cursor);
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
        ..color = Colors.green.shade700
        ..strokeWidth = 5
        ..style = PaintingStyle.stroke,
    );
    canvas.drawCircle(
      project(route[cursor == 0 ? 0 : math.min(cursor - 1, route.length - 1)]),
      8,
      Paint()..color = Colors.blue.shade700,
    );
  }

  @override
  bool shouldRepaint(_CircuitPainter old) => old.cursor != cursor;
}
