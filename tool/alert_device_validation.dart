import 'dart:async';
import 'package:flutter/material.dart';
import 'package:coleta_gps/features/citizen/domain/collection_journey.dart';
import 'package:coleta_gps/services/citizen_test_notifications.dart';
import 'alert_validation_fixture.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xff00b894)),
      home: const AlertDeviceValidation(),
    ),
  );
}

class AlertDeviceValidation extends StatefulWidget {
  const AlertDeviceValidation({super.key});
  @override
  State<AlertDeviceValidation> createState() => _AlertDeviceValidationState();
}

class _AlertDeviceValidationState extends State<AlertDeviceValidation>
    with WidgetsBindingObserver {
  final fixture = AlertValidationFixture();
  final notifications = CitizenTestNotifications();
  final deliveries = <CollectionJourneyStage, bool>{};
  Timer? timer;
  bool running = false, busy = false, mapOpen = false;
  String? error, feedback;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  Future<void> start() async {
    if (busy || running || fixture.finished) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (!await notifications.requestPermission()) {
        throw StateError(
          'Permita as notificações deste aplicativo de teste no Android.',
        );
      }
      if (!mounted) return;
      setState(() => running = true);
      await tick();
      if (running) {
        timer = Timer.periodic(const Duration(seconds: 6), (_) => tick());
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> tick() async {
    if (!running || !mounted) return;
    try {
      final stage = fixture.step(DateTime.now());
      if (!fixture.mapAvailable) mapOpen = false;
      if (stage != null) {
        final shown = await notifications.showApproach(stage: stage.name);
        if (!mounted) return;
        deliveries[stage] = shown;
        debugPrint(
          'ALERT_DEVICE_STAGE:${stage.name}:android=$shown:map=${fixture.mapAvailable}',
        );
      }
      if (fixture.finished) {
        running = false;
        timer?.cancel();
        debugPrint(
          'ALERT_DEVICE_FINISHED:stages=${fixture.emitted.map((s) => s.name).join(",")}:notifications=${deliveries.values.where((v) => v).length}:map=${fixture.mapAvailable}:firebase=false',
        );
      }
      setState(() {});
    } catch (e) {
      timer?.cancel();
      if (mounted) {
        setState(() {
          running = false;
          error = e.toString();
        });
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && running) {
      timer?.cancel();
      setState(() {
        running = false;
        mapOpen = false;
      });
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  static String label(CollectionJourneyStage stage) => switch (stage) {
    CollectionJourneyStage.waiting => 'Aguardando início',
    CollectionJourneyStage.started => '1. Percurso iniciado',
    CollectionJourneyStage.approaching => '2. Acompanhamento liberado',
    CollectionJourneyStage.imminent => '3. Prepare seu lixo',
    CollectionJourneyStage.passed => '4. Caminhão passou pelo ponto',
  };

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Validação de alertas')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'SIMULAÇÃO LOCAL',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 22),
        ),
        const Text(
          'Sem coleta real, contas, GPS ou envio ao Firebase. Ponto e trajeto fictícios. Cada etapa leva 6 segundos.',
        ),
        const SizedBox(height: 16),
        Text(
          label(fixture.journey.stage),
          style: const TextStyle(fontSize: 20),
        ),
        for (final entry in deliveries.entries)
          Text(
            '${label(entry.key)} — Android: ${entry.value ? "aviso publicado" : "bloqueado"}',
          ),
        const SizedBox(height: 12),
        if (fixture.mapAvailable)
          FilledButton(
            onPressed: () => setState(() => mapOpen = !mapOpen),
            child: const Text('Ver caminhão • simulação'),
          ),
        if (mapOpen && fixture.mapAvailable)
          SizedBox(
            height: 120,
            child: CustomPaint(painter: _ValidationRoutePainter(fixture)),
          ),
        if (fixture.journey.stage == CollectionJourneyStage.passed) ...[
          const Text(
            'O acompanhamento foi encerrado. Como foi a coleta simulada?',
          ),
          for (final answer in [
            'Foi coletado',
            'Perdi a coleta',
            'Deixei para a próxima',
          ])
            OutlinedButton(
              onPressed: feedback != null
                  ? null
                  : () {
                      setState(() => feedback = answer);
                      debugPrint('ALERT_DEVICE_FEEDBACK:local-only=true');
                    },
              child: Text(answer),
            ),
          if (feedback != null)
            Text('Resposta local: $feedback. Nenhum dado enviado.'),
        ],
        if (error != null)
          Text(error!, style: const TextStyle(color: Colors.red)),
        if (!fixture.finished)
          FilledButton(
            onPressed: running || busy ? null : start,
            child: Text(
              running
                  ? 'Simulação em andamento'
                  : fixture.cursor < 0
                  ? 'Iniciar simulação'
                  : 'Retomar simulação',
            ),
          ),
        if (fixture.finished)
          const Text(
            'Simulação concluída. Os avisos estão identificados como SIMULAÇÃO no Android.',
          ),
      ],
    ),
  );
}

class _ValidationRoutePainter extends CustomPainter {
  _ValidationRoutePainter(this.fixture) : longitude = fixture.truck?.longitude;
  final AlertValidationFixture fixture;
  final double? longitude;
  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = Colors.orange
      ..strokeWidth = 6;
    double x(double lng) => 20 + (lng + 48.5) / .01 * (size.width - 40);
    canvas.drawLine(Offset(20, 55), Offset(size.width - 20, 55), line);
    canvas.drawCircle(
      Offset(x(AlertValidationFixture.pickup.longitude), 55),
      9,
      Paint()..color = Colors.blue,
    );
    if (longitude != null) {
      canvas.drawCircle(
        Offset(x(longitude!), 55),
        8,
        Paint()..color = Colors.green,
      );
    }
    final text = TextPainter(
      text: const TextSpan(
        text: 'Esquema fictício • azul: ponto • verde: caminhão',
        style: TextStyle(color: Colors.black, fontSize: 11),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: size.width);
    text.paint(canvas, const Offset(0, 88));
  }

  @override
  bool shouldRepaint(_ValidationRoutePainter oldDelegate) =>
      longitude != oldDelegate.longitude;
}
