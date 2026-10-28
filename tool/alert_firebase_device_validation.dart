import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart' show getDatabasesPath;
import 'package:coleta_gps/core/services/sqlite_offline_sync_queue.dart';
import 'package:coleta_gps/features/citizen/data/operational_gps_bridge.dart';
import 'package:coleta_gps/features/citizen/data/collection_feedback_repository.dart';
import 'package:coleta_gps/features/citizen/data/public_collection_feed.dart';
import 'package:coleta_gps/features/citizen/data/public_collection_execution_feed.dart';
import 'package:coleta_gps/features/citizen/data/public_collection_sample.dart';
import 'package:coleta_gps/features/citizen/data/operational_collection_link.dart';
import 'package:coleta_gps/features/citizen/domain/citizen_approach_session.dart';
import 'package:coleta_gps/features/citizen/domain/collection_approach.dart';
import 'package:coleta_gps/features/citizen/domain/collection_journey.dart';
import 'package:coleta_gps/features/tracking/domain/models/telemetry_point.dart';
import 'package:coleta_gps/services/citizen_test_notifications.dart';
import 'alert_validation_fixture.dart';
import 'package:coleta_gps/features/tracking/data/repositories/firestore_daily_execution.dart';
import 'package:coleta_gps/features/tracking/data/repositories/tracking_repository.dart';
import 'package:coleta_gps/features/tracking/domain/models/daily_execution.dart';
import 'package:coleta_gps/features/tracking/domain/models/finalization_request.dart';
import 'package:coleta_gps/features/tracking/domain/models/vehicle_telemetry.dart';
import 'package:coleta_gps/models/collection_route_model.dart';
import 'package:coleta_gps/models/route_history_model.dart';

const demoProject = 'demo-rotalimpa-device';
const routeId = 'validation-route';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xff00b894)),
      home: const FirebaseAlertValidation(),
    ),
  );
}

/// Two authenticated Firebase clients, both forcibly routed to local emulators.
/// Never calls a default Firebase instance or uses production account details.
class FirebaseAlertValidation extends StatefulWidget {
  const FirebaseAlertValidation({super.key});
  @override
  State<FirebaseAlertValidation> createState() =>
      _FirebaseAlertValidationState();
}

class _FirebaseAlertValidationState extends State<FirebaseAlertValidation>
    with WidgetsBindingObserver {
  static const channel = MethodChannel('br.com.rotalimpa/notificacoes');
  final session = CitizenApproachSession();
  final journey = CollectionJourney();
  final alerts = <CollectionJourneyStage>[];
  final deliveries = <CollectionJourneyStage, bool>{};
  FirebaseFirestore? residentDb, driverDb;
  OperationalGpsBridge? bridge;
  StreamSubscription<PublicCollectionSample?>? feed;
  StreamSubscription<dynamic>? executionFeed;
  OperationalCollectionLink? link;
  String sessionId = '';
  String message = 'Pronto para conectar ao Firebase local.';
  String? error, feedback;
  bool busy = false, running = false, completed = false, feedbackBusy = false;
  bool accessDeniedAsExpected = false;
  bool dailyVerified = false, pauseVerified = false, receiptVerified = false;
  PublicCollectionSample? latest;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  Future<(FirebaseFirestore, FirebaseAuth)> client(String role) async {
    final app = await Firebase.initializeApp(
      name: 'alert-local-$role',
      options: const FirebaseOptions(
        apiKey: 'AIzaSyEmulatorOnly000000000000000000000',
        appId: '1:1234567890:android:0000000000000000000000',
        messagingSenderId: '1234567890',
        projectId: demoProject,
      ),
    );
    if (app.options.projectId != demoProject ||
        !demoProject.startsWith('demo-')) {
      throw StateError('Validação bloqueada fora do projeto demo.');
    }
    final db = FirebaseFirestore.instanceFor(app: app);
    db.useFirestoreEmulator('127.0.0.1', 8085, automaticHostMapping: false);
    db.settings = const Settings(persistenceEnabled: false, sslEnabled: false);
    if (db.settings.host != '127.0.0.1:8085') {
      throw StateError('Conexão fora do emulador bloqueada.');
    }
    final auth = FirebaseAuth.instanceFor(app: app);
    await auth.useAuthEmulator('127.0.0.1', 9099, automaticHostMapping: false);
    await auth.signInWithEmailAndPassword(
      email: '$role@alerts.example.test',
      password: 'EmulatorOnly-NotARealSecret-123',
    );
    if (auth.currentUser?.uid != 'validation-$role') {
      throw StateError('Identidade de teste divergente.');
    }
    return (db, auth);
  }

  Future<void> waitUntil(bool Function() predicate, String description) async {
    final end = DateTime.now().add(const Duration(seconds: 20));
    while (!predicate()) {
      if (!mounted || DateTime.now().isAfter(end)) {
        throw StateError('Sem confirmação: $description');
      }
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }

  Future<void> notify(CollectionJourneyStage stage) async {
    if (alerts.contains(stage)) return;
    alerts.add(stage);
    final delivered =
        await channel.invokeMethod<bool>('showCollectionAlert', {
          'stage': stage.name,
          'key': '$demoProject:$sessionId:${stage.name}',
          'simulation': true,
        }) ==
        true;
    deliveries[stage] = delivered;
    debugPrint(
      'ALERT_FIREBASE_STAGE:${stage.name}:android=$delivered:emulator=true',
    );
    if (mounted) setState(() {});
  }

  Future<void> acceptSample(PublicCollectionSample? sample) async {
    if (sample == null) {
      session.disconnect();
      latest = null;
      return;
    }
    if (!running || sample.sample.sessionId != sessionId) {
      return;
    }
    latest = sample;
    final now = DateTime.now();
    session.accept(sample, now);
    final pass = link!.matcher.passes.single;
    final result = session.evaluate(
      pass: pass,
      citizen: MatchedCollectionPosition(
        position: AlertValidationFixture.pickup,
        accuracy: 3,
        observedAt: now,
        passId: pass.id,
        streetId: pass.streetId,
        revision: pass.revision,
        confirmed: true,
      ),
      now: now,
    );
    final stage = journey.update(
      result,
      key: sessionId,
      observedAt: sample.sample.location.observedAt,
    );
    if (stage != null) await notify(stage);
  }

  Future<void> publishAndConfirm(TelemetryPoint point) async {
    bridge!.accept(
      point,
      sessionId,
      simulatedOperation: false,
      mockedGps: false,
    );
    await waitUntil(
      () =>
          latest?.sample.location.observedAt.millisecondsSinceEpoch ==
          point.timestamp.millisecondsSinceEpoch,
      'posição confirmada pelo servidor e recebida pelo morador',
    );
  }

  Future<void> start() async {
    if (busy || running || completed) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (!await CitizenTestNotifications().requestPermission()) {
        throw StateError('Autorize as notificações no Android.');
      }
      final (driver, driverAuth) = await client('driver');
      final (resident, _) = await client('resident');
      driverDb = driver;
      residentDb = resident;
      final binding = await resident
          .collection('vinculos_moradores')
          .doc('validation-resident')
          .get(const GetOptions(source: Source.server));
      link = OperationalCollectionLink.fromMap(
        Map<String, dynamic>.from(binding.data()!['configuracao'] as Map),
      );
      try {
        await resident.collection('acompanhamento_publico').doc(routeId).set({
          'invalid': true,
        });
        throw StateError('Morador conseguiu publicar GPS.');
      } on FirebaseException catch (e) {
        if (e.code != 'permission-denied') rethrow;
        accessDeniedAsExpected = true;
      }
      debugPrint(
        'ALERT_FIREBASE_PRIVACY:resident-write-denied=$accessDeniedAsExpected',
      );
      bridge = OperationalGpsBridge(firestore: driver, auth: driverAuth);
      await bridge!.bind(routeId);
      const route = CollectionRouteModel(
        id: routeId,
        escalaId: 'validation-scale',
        dia: 'Validação isolada',
        bairro: 'Percurso fictício',
        tempoEstimado: 'Não operacional',
        motorista: 'Motorista fictício',
        motoristaUid: 'validation-driver',
        emailMotorista: 'driver@alerts.example.test',
        veiculo: 'Caminhão fictício',
        turno: 'Noite',
        diasSemana: [1, 2, 3, 4, 5, 6, 7],
      );
      final daily = DailyExecution(route: route, start: DateTime.now());
      final coordinator = FirestoreDailyExecution(
        firestore: driver,
        auth: driverAuth,
      );
      final outbox = SqliteOfflineSyncQueue(
        ownerUid: 'validation-driver',
        databasePath:
            '${await getDatabasesPath()}/daily_validation_${daily.start.microsecondsSinceEpoch}.db',
      );
      final repository = TrackingRepository(
        firestore: driver,
        auth: driverAuth,
        offlineQueue: outbox,
      );
      sessionId = daily.sessionId;
      await coordinator.start(daily);
      final before = await driver
          .doc(daily.path)
          .get(const GetOptions(source: Source.server));
      final reserved = await driver
          .doc(daily.lockPath)
          .get(const GetOptions(source: Source.server));
      if (before.data()?['status'] != 'coletando' ||
          reserved.data()?['sessaoId'] != sessionId) {
        throw StateError('Reserva diária não confirmada antes do GPS.');
      }
      dailyVerified = true;
      debugPrint(
        'ALERT_DAILY_RESERVED:before-gps=true:mutex=true:emulator=true',
      );
      var competingBlocked = false;
      try {
        await coordinator.start(
          DailyExecution(
            route: route,
            start: daily.start.add(const Duration(milliseconds: 1)),
          ),
        );
      } on StateError {
        competingBlocked = true;
      }
      if (!competingBlocked) {
        throw StateError('Segunda sessão substituiu a reserva.');
      }
      debugPrint('ALERT_DAILY_CONCURRENCY:second-session-blocked=true');
      running = true;
      feed = PublicCollectionFeed(firestore: resident).watch(routeId).listen((
        s,
      ) {
        unawaited(
          acceptSample(s).catchError((Object e) {
            if (mounted) setState(() => error = e.toString());
          }),
        );
      });
      executionFeed = PublicCollectionExecutionFeed(firestore: resident)
          .watch(routeId)
          .listen((event) {
            if (event?.sessionId == sessionId &&
                event?.activeAt(DateTime.now()) == true &&
                alerts.isEmpty) {
              journey.update(
                const CollectionApproach(ApproachStatus.tooFar),
                key: sessionId,
                observedAt: event!.startedAt,
              );
              unawaited(notify(CollectionJourneyStage.started));
            }
          });
      await bridge!.start(sessionId, simulatedOperation: false);
      await waitUntil(
        () => alerts.contains(CollectionJourneyStage.started),
        'evento de início recebido pelo morador',
      );
      await coordinator.pause(daily);
      await bridge!.stop();
      final paused = await driver
          .doc(daily.lockPath)
          .get(const GetOptions(source: Source.server));
      if (paused.data()?['status'] != 'pausado') {
        throw StateError('Pausa perdeu a reserva.');
      }
      await coordinator.start(daily);
      await bridge!.start(sessionId, simulatedOperation: false);
      final resumed = await driver
          .doc(daily.path)
          .get(const GetOptions(source: Source.server));
      if (resumed.data()?['iniciadoEm'] != before.data()?['iniciadoEm'] ||
          resumed.data()?['sessaoId'] != sessionId) {
        throw StateError('Retomada alterou o início ou a sessão.');
      }
      pauseVerified = true;
      debugPrint(
        'ALERT_DAILY_RESUMED:start-preserved=true:session-preserved=true',
      );
      final points = <TelemetryPoint>[];
      for (final lng in AlertValidationFixture.positions) {
        if (!mounted || !running) throw StateError('Simulação interrompida.');
        setState(
          () => message =
              'GPS fictício enviado pelo cliente motorista; aguardando confirmação do morador…',
        );
        final stamp = DateTime.now();
        final point = TelemetryPoint(
          latitude: -1.45,
          longitude: lng,
          accuracy: 3,
          timestamp: stamp,
        );
        points.add(point);
        await repository.atualizarPosicaoAtiva(
          VehicleTelemetry(
            veiculoId: route.veiculo,
            motoristaEmail: route.emailMotorista,
            rotaId: routeId,
            latitude: point.latitude,
            longitude: point.longitude,
            speed: 2,
            heading: 90,
            status: 'em_rota',
            ultimaAtualizacao: stamp,
          ),
        );
        await publishAndConfirm(point);
        await Future<void>.delayed(const Duration(seconds: 7));
      }
      await waitUntil(
        () => alerts.contains(CollectionJourneyStage.passed),
        'passagem confirmada',
      );
      await waitUntil(
        () => deliveries.length == 4,
        'confirmação dos quatro avisos no Android',
      );
      if (deliveries.values.any((delivered) => !delivered)) {
        throw StateError('Há aviso bloqueado no Android.');
      }
      await repository.sincronizarPingsOffline();
      if (await repository.pingsOfflinePendentes != 0) {
        throw StateError('Há posições ainda pendentes.');
      }
      final history = RouteHistoryModel(
        id: 'daily-${daily.start.millisecondsSinceEpoch}',
        rotaId: routeId,
        bairro: route.bairro,
        motorista: route.motorista,
        veiculo: route.veiculo,
        turno: route.turno,
        tempoEstimado: route.tempoEstimado,
        tempoReal: 'Validação',
        distanciaPercorrida: 'Fictícia',
        trechosValidados: '${points.length}',
        progresso: 1,
        status: 'Concluída',
        dataFinalizacao: DateTime.now(),
      );
      final request = FinalizationRequest(
        history: history,
        motoristaEmail: route.emailMotorista,
        inicio: daily.start,
        points: points,
        execution: daily,
      );
      await repository.finalizarOperacao(request);
      // Retry the identical request: no second receipt or changed history.
      await repository.finalizarOperacao(request);
      final receiptId = 'validation-driver_${history.id}';
      final ledger = await driver
          .doc(daily.path)
          .get(const GetOptions(source: Source.server));
      final mutex = await driver
          .doc(daily.lockPath)
          .get(const GetOptions(source: Source.server));
      final receipt = await driver
          .doc('historico_rotas/$receiptId')
          .get(const GetOptions(source: Source.server));
      final personal = await driver
          .doc('usuarios/validation-driver/historico_rotas/${history.id}')
          .get(const GetOptions(source: Source.server));
      final active = await driver
          .collection('veiculos_ativos')
          .doc(route.veiculo)
          .get(const GetOptions(source: Source.server));
      if (ledger.data()?['status'] != 'concluido' ||
          mutex.data()?['reciboId'] != receiptId ||
          receipt.data()?['totalPontos'] != points.length ||
          !personal.exists ||
          active.exists) {
        throw StateError(
          'Encerramento não confirmou históricos, reserva e retirada do veículo.',
        );
      }
      receiptVerified = true;
      debugPrint(
        'ALERT_DAILY_RECEIPT:global=true:personal=true:points=${points.length}:mutex-completed=true:active-removed=true:idempotent=true',
      );
      await bridge!.finish(sessionId);
      await outbox.close();
      final finished = await resident
          .collection('execucoes_coleta')
          .doc(routeId)
          .get(const GetOptions(source: Source.server));
      if (finished.data()?['status'] != 'concluido') {
        throw StateError('Encerramento público não confirmado.');
      }
      completed = true;
      debugPrint(
        'ALERT_FIREBASE_COMPLETE:stages=${alerts.map((e) => e.name).join(",")}:android=${deliveries.values.where((v) => v).length}:resident-write-denied=$accessDeniedAsExpected:public-completed=true:project=$demoProject',
      );
      if (mounted) {
        setState(
          () => message =
              'Quatro etapas recebidas pelo Firebase local. Acompanhamento encerrado. Responda ao feedback.',
        );
      }
    } catch (e) {
      debugPrint('ALERT_FIREBASE_FAILED:$e');
      if (mounted) setState(() => error = e.toString());
    } finally {
      running = false;
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> saveFeedback(CollectionFeedbackAnswer answer) async {
    if (feedbackBusy || feedback != null || !completed) return;
    setState(() => feedbackBusy = true);
    try {
      await CollectionFeedbackRepository(firestore: residentDb).save(
        residentUid: 'validation-resident',
        routeId: routeId,
        passId: 'test-pass',
        sessionId: sessionId,
        revision: 'test-v1',
        answer: answer,
      );
      final saved = await residentDb!
          .collection('feedback_coletas')
          .doc('validation-resident:$sessionId:test-pass')
          .get(const GetOptions(source: Source.server));
      if (saved.metadata.isFromCache ||
          saved.data()?['resposta'] != answer.value ||
          saved.data()?['registradoEm'] is! Timestamp) {
        throw StateError('Feedback não confirmado no servidor local.');
      }
      feedback = answer.value;
      debugPrint(
        'ALERT_FIREBASE_FEEDBACK:server-confirmed=true:project=$demoProject',
      );
    } catch (e) {
      error = e.toString();
    } finally {
      if (mounted) setState(() => feedbackBusy = false);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && running) running = false;
  }

  @override
  void dispose() {
    running = false;
    feed?.cancel();
    executionFeed?.cancel();
    unawaited(bridge?.dispose());
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('SIMULAÇÃO • Firebase local')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'AMBIENTE ISOLADO',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 22),
        ),
        const Text(
          'Motorista e morador fictícios, com logins diferentes. Regras atuais do projeto. Nenhum dado da coleta real.',
        ),
        Text(message),
        const SizedBox(height: 12),
        for (final stage in alerts)
          Text(
            '${stage.name} • Android: ${deliveries[stage] == true ? "publicado" : "aguardando/bloqueado"}',
          ),
        if (accessDeniedAsExpected)
          const Text('Privacidade: morador impedido de publicar GPS.'),
        if (dailyVerified)
          const Text(
            'Execução diária reservada antes do GPS; segunda sessão bloqueada.',
          ),
        if (pauseVerified)
          const Text('Pausa e retomada preservaram início, sessão e reserva.'),
        if (receiptVerified)
          const Text(
            'Recibo e histórico confirmados; veículo retirado; reenvio sem duplicação.',
          ),
        if (journey.stage == CollectionJourneyStage.approaching ||
            journey.stage == CollectionJourneyStage.imminent)
          const Text(
            'Acompanhamento liberado • posição fictícia recebida pela rede.',
          ),
        if (completed) ...[
          const Text('Acompanhamento encerrado. Como foi a coleta simulada?'),
          for (final answer in CollectionFeedbackAnswer.values)
            OutlinedButton(
              onPressed: feedback != null || feedbackBusy
                  ? null
                  : () => saveFeedback(answer),
              child: Text(switch (answer) {
                CollectionFeedbackAnswer.collected => 'Foi coletado',
                CollectionFeedbackAnswer.missed => 'Perdi a coleta',
                CollectionFeedbackAnswer.nextTime => 'Deixei para a próxima',
              }),
            ),
          if (feedback != null)
            const Text('Feedback confirmado no servidor local.'),
        ],
        if (error != null)
          Text(error!, style: const TextStyle(color: Colors.red)),
        if (!completed)
          FilledButton(
            onPressed: busy ? null : start,
            child: Text(
              busy ? 'Validando pela rede…' : 'Iniciar validação integrada',
            ),
          ),
      ],
    ),
  );
}
