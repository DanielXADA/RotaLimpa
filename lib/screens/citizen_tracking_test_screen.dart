import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../features/citizen/domain/citizen_collection_demo.dart';
import '../features/citizen/domain/collection_approach.dart';

class CitizenTrackingTestScreen extends StatefulWidget {
  const CitizenTrackingTestScreen({super.key});
  @override
  State<CitizenTrackingTestScreen> createState() =>
      _CitizenTrackingTestScreenState();
}

class _CitizenTrackingTestScreenState extends State<CitizenTrackingTestScreen>
    with WidgetsBindingObserver {
  final demo = CitizenCollectionDemo();
  Timer? timer;
  bool running = false, started = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  void start() {
    timer?.cancel();
    demo.resume();
    setState(() {
      running = true;
      started = true;
    });
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        demo.step(DateTime.now());
        if (demo.finished) {
          timer?.cancel();
          running = false;
        }
      });
    });
  }

  void pause() {
    timer?.cancel();
    setState(() {
      running = false;
      demo.pause();
    });
  }

  void reset() {
    timer?.cancel();
    setState(() {
      running = false;
      started = false;
      demo.reset();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && running) {
      pause();
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  String get message {
    if (!started) {
      return 'Pronto para testar';
    }
    if (demo.finished) {
      return 'Simulação concluída';
    }
    if (!running) {
      return 'Simulação pausada';
    }
    return switch (demo.approach.status) {
      ApproachStatus.approaching =>
        'Aviso de teste: caminhão se aproximando pela sua rua',
      ApproachStatus.alreadyPassed =>
        'O caminhão simulado já passou pelo ponto',
      ApproachStatus.uncertainLocation ||
      ApproachStatus.ambiguousGeometry ||
      ApproachStatus.wrongStreet => 'Posição incerta: nenhum aviso liberado',
      _ => 'Aguardando aproximação confirmada',
    };
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Teste de acompanhamento')),
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Chip(
            label: Text('SIMULAÇÃO LOCAL'),
            avatar: Icon(Icons.science_outlined),
          ),
          const SizedBox(height: 12),
          const Text(
            'São Brás',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          Text(demo.streetName),
          const SizedBox(height: 12),
          const Text(
            'Caminhão e cidadão usam posições simuladas. Este teste não usa sua localização, não envia dados e não registra coleta.',
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: demo.showMap ? Colors.green.shade50 : Colors.grey.shade100,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              message,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 12),
          Text('Avisos neste teste: ${demo.alerts}'),
          if (demo.showMap) ...[
            const SizedBox(height: 16),
            const Text(
              'Acompanhamento após o aviso',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const Text('Mapa esquemático • posições simuladas'),
            Semantics(
              label:
                  'Mapa de teste: caminhão azul e cidadão verde na mesma rua',
              child: SizedBox(
                height: 220,
                child: CustomPaint(
                  painter: _TestTrackingPainter(
                    demo.pass.geometry,
                    demo.truckPosition!,
                    demo.citizenPosition,
                  ),
                ),
              ),
            ),
            const Text('Azul: caminhão simulado • Verde: cidadão simulado'),
            Text(
              'Distância pelo percurso: ${demo.approach.distanceAlongStreet!.round()} m',
            ),
          ] else ...[
            const SizedBox(height: 14),
            const Text(
              'O mapa de acompanhamento aparece somente após um aviso válido.',
            ),
          ],
          const SizedBox(height: 20),
          LinearProgressIndicator(
            value: demo.cursor / demo.route.length,
            minHeight: 8,
          ),
          const SizedBox(height: 16),
          if (!demo.finished)
            ElevatedButton.icon(
              onPressed: running ? pause : start,
              icon: Icon(running ? Icons.pause : Icons.play_arrow),
              label: Text(
                running
                    ? 'Pausar teste'
                    : started
                    ? 'Retomar teste'
                    : 'Iniciar teste',
              ),
            ),
          if (started)
            TextButton(onPressed: reset, child: const Text('Reiniciar teste')),
          const SizedBox(height: 12),
          const Text(
            'Coleta real e alertas fora do aplicativo ainda não estão ativados.',
          ),
        ],
      ),
    ),
  );
}

class _TestTrackingPainter extends CustomPainter {
  _TestTrackingPainter(this.route, this.truck, this.citizen);
  final List<LatLng> route;
  final LatLng truck, citizen;
  @override
  void paint(Canvas canvas, Size size) {
    final minX = route.map((p) => p.longitude).reduce(math.min);
    final maxX = route.map((p) => p.longitude).reduce(math.max);
    final minY = route.map((p) => p.latitude).reduce(math.min);
    final maxY = route.map((p) => p.latitude).reduce(math.max);
    final scale = math.min(
      (size.width - 40) / (maxX - minX),
      (size.height - 40) / math.max(maxY - minY, .0001),
    );
    Offset project(LatLng p) => Offset(
      20 + (p.longitude - minX) * scale,
      size.height / 2 + (minY + (maxY - minY) / 2 - p.latitude) * scale,
    );
    final path = Path()
      ..moveTo(project(route.first).dx, project(route.first).dy);
    for (final point in route.skip(1)) {
      final p = project(point);
      path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.grey.shade500
        ..strokeWidth = 8
        ..style = PaintingStyle.stroke,
    );
    canvas.drawCircle(
      project(citizen),
      10,
      Paint()..color = Colors.green.shade700,
    );
    canvas.drawCircle(project(truck), 8, Paint()..color = Colors.blue.shade700);
  }

  @override
  bool shouldRepaint(_TestTrackingPainter old) =>
      old.truck != truck || old.citizen != citizen;
}
