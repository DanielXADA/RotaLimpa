import '../features/citizen/domain/collection_journey.dart';
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../models/map_test_course.dart';
import '../models/citizen_pickup_point.dart';
import '../services/citizen_test_notifications.dart';
import '../features/citizen/data/public_collection_sample.dart';
import '../features/citizen/domain/citizen_approach_session.dart';
import '../features/citizen/domain/collection_approach.dart';
import '../features/tracking/domain/models/telemetry_point.dart';

class CitizenRemoteTestScreen extends StatefulWidget {
  const CitizenRemoteTestScreen({super.key});
  @override
  State<CitizenRemoteTestScreen> createState() =>
      _CitizenRemoteTestScreenState();
}

class _CitizenRemoteTestScreenState extends State<CitizenRemoteTestScreen>
    with WidgetsBindingObserver {
  final code = TextEditingController();
  final notifications = CitizenTestNotifications();
  final session = CitizenApproachSession();
  final journey = CollectionJourney();
  PublicCollectionSample? currentSample;
  bool mapOpen = false;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? feed;
  StreamSubscription<User?>? auth;
  Timer? clock, gpsTimer;
  Position? position;
  CitizenPickupPoint? pickup;
  LatLng? get collectionPoint =>
      pickup?.position ??
      (position == null
          ? null
          : LatLng(position!.latitude, position!.longitude));
  MapTestCourse? course;
  LatLng? truck;
  bool connected = false,
      connecting = false,
      gpsBusy = false,
      permission = false,
      alerted = false;
  int generation = 0, alerts = 0;
  String? uid, currentTest;
  String message = 'Informe o código preparado pela administração.';
  CollectionApproach approach = const CollectionApproach(
    ApproachStatus.unavailable,
  );
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    auth = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (uid != null && user?.uid != uid) {
        disconnect(
          'A conta mudou. Conecte novamente com a conta participante.',
        );
      }
    });
  }

  void disconnect(String reason) {
    generation++;
    feed?.cancel();
    feed = null;
    clock?.cancel();
    gpsTimer?.cancel();
    session.disconnect();
    currentSample = null;
    mapOpen = false;
    position = null;
    pickup = null;
    course = null;
    truck = null;
    gpsBusy = false;
    if (mounted) {
      setState(() {
        connected = false;
        connecting = false;
        approach = const CollectionApproach(ApproachStatus.unavailable);
        message = reason;
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && (connected || connecting)) {
      disconnect(
        'Teste pausado ao sair do aplicativo. Conecte novamente para continuar.',
      );
    }
  }

  Future<void> connect() async {
    final id = code.text.trim();
    if (!RegExp(r'^[a-zA-Z0-9_-]{8,80}$').hasMatch(id)) {
      setState(
        () => message = 'Copie o código completo fornecido pela administração.',
      );
      return;
    }
    disconnect('Preparando GPS e notificações…');
    final token = generation;
    setState(() => connecting = true);
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw StateError('Entre com a conta de morador participante.');
      }
      uid = user.uid;
      final profile = await FirebaseFirestore.instance
          .collection('usuarios')
          .doc(user.uid)
          .get(const GetOptions(source: Source.server));
      if (!mounted || token != generation) return;
      final address = profile.data()?['endereco'];
      pickup = address is Map
          ? CitizenPickupPoint.fromMap(address['pontoColeta'])
          : null;
      if (pickup == null) {
        if (!await Geolocator.isLocationServiceEnabled()) {
          throw StateError('Ative a localização ou salve seu ponto de coleta.');
        }
        var access = await Geolocator.checkPermission();
        if (access == LocationPermission.denied) {
          access = await Geolocator.requestPermission();
        }
        if (access == LocationPermission.denied ||
            access == LocationPermission.deniedForever) {
          throw StateError('Autorize a localização precisa para este teste.');
        }
      }
      permission = await notifications.requestPermission();
      if (!mounted || token != generation) return;
      if (currentTest != id) {
        session.reset();
        alerted = false;
        alerts = 0;
        currentTest = id;
      }
      setState(() {
        connected = true;
        connecting = false;
        message = pickup != null
            ? 'Usando seu ponto de coleta salvo. Aguardando a simulação…'
            : 'Aguardando o teste e um GPS preciso…';
      });
      feed = FirebaseFirestore.instance
          .collection('testes_proximidade')
          .doc(id)
          .snapshots(includeMetadataChanges: true)
          .listen(
            (snapshot) {
              if (!mounted || token != generation) return;
              if (snapshot.metadata.isFromCache ||
                  snapshot.metadata.hasPendingWrites) {
                session.disconnect();
                currentSample = null;
                mapOpen = false;
                setState(() {
                  truck = null;
                  approach = const CollectionApproach(
                    ApproachStatus.unavailable,
                  );
                  message = 'Aguardando confirmação do servidor.';
                });
                return;
              }
              try {
                final data = snapshot.data();
                if (data == null ||
                    data['participanteUid'] != uid ||
                    data['atualizadoEm'] is! Timestamp ||
                    data['sessaoId'] is! String) {
                  throw const FormatException();
                }
                final parsed = MapTestCourse.fromMap(
                  Map<String, dynamic>.from(data['curso'] as Map),
                );
                if (!parsed.reviewed) throw const FormatException();
                final lat = (data['latitude'] as num).toDouble(),
                    lng = (data['longitude'] as num).toDouble();
                if (!lat.isFinite ||
                    !lng.isFinite ||
                    lat.abs() > 90 ||
                    lng.abs() > 180) {
                  throw const FormatException();
                }
                final sample = PublicCollectionSample.fromMap({
                  'municipioId': 1501402,
                  'sessaoId': data['sessaoId'],
                  'passagemId': 'teste',
                  'ruaId': 'percurso-teste',
                  'revisao': id,
                  'latitude': lat,
                  'longitude': lng,
                  'precisao': 3,
                  'observadoEm': data['atualizadoEm'],
                  'atualizadoEm': data['atualizadoEm'],
                  'status': data['status'],
                  'publicado': true,
                });
                currentSample = sample;
                course = parsed;
                truck = sample.sample.location.position;
                evaluate();
              } catch (_) {
                session.disconnect();
                currentSample = null;
                mapOpen = false;
                setState(() {
                  truck = null;
                  approach = const CollectionApproach(
                    ApproachStatus.unavailable,
                  );
                  message = 'Teste incompleto ou sem posição válida.';
                });
              }
            },
            onError: (_) => disconnect(
              'Não foi possível acessar o teste. Confira o código, a conta participante e a conexão.',
            ),
          );
      clock = Timer.periodic(const Duration(seconds: 1), (_) => evaluate());
      if (pickup == null) {
        gpsTimer = Timer.periodic(
          const Duration(seconds: 5),
          (_) => refreshGps(token),
        );
        await refreshGps(token);
      } else {
        evaluate();
      }
    } catch (e) {
      if (mounted && token == generation) {
        disconnect(
          e is StateError
              ? e.message.toString()
              : 'Não foi possível preparar o teste.',
        );
      }
    }
  }

  Future<void> refreshGps(int token) async {
    if (gpsBusy || token != generation || !connected) return;
    gpsBusy = true;
    try {
      final next = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
      if (mounted && token == generation) {
        position = next;
        evaluate();
      }
    } catch (_) {
      if (mounted && token == generation) {
        position = null;
        setState(
          () => message =
              'GPS indisponível. Aguarde em um local com boa recepção.',
        );
        evaluate();
      }
    } finally {
      if (token == generation) gpsBusy = false;
    }
  }

  void evaluate() {
    if (!mounted || !connected) return;
    final c = course;
    final p =
        pickup?.forSimulation(DateTime.now()) ??
        (position == null
            ? null
            : TelemetryPoint(
                latitude: position!.latitude,
                longitude: position!.longitude,
                accuracy: position!.accuracy,
                timestamp: position!.timestamp,
              ));
    if (c == null || p == null) {
      setState(() {
        approach = const CollectionApproach(ApproachStatus.unavailable);
        message = p == null
            ? 'Aguardando GPS real do celular…'
            : 'Aguardando a simulação da administração…';
      });
      return;
    }
    final now = DateTime.now();
    final matched = c
        .matcher(currentTest!)
        .match(
          TelemetryPoint(
            latitude: p.latitude,
            longitude: p.longitude,
            accuracy: p.accuracy,
            timestamp: p.timestamp,
          ),
          now,
        );
    if (matched == null) {
      final offset = CollectionApproachEvaluator.projectPosition(
        LatLng(p.latitude, p.longitude),
        c.points,
      ).offset;
      setState(() {
        approach = const CollectionApproach(ApproachStatus.uncertainLocation);
        message = pickup != null
            ? 'Seu ponto salvo está a ${offset.round()} m do percurso. A associação à rua não foi confirmada. Confira o ponto e o trajeto antes de reiniciar.'
            : p.accuracy > 15
            ? 'GPS com precisão de ${p.accuracy.round()} m. É necessário 15 m ou melhor.'
            : 'Sua posição não coincide de forma segura com o percurso ou pode pertencer a outra rua.';
      });
      return;
    }
    final latest = currentSample;
    if (latest == null || !latest.availableAt(now)) {
      // Um horário ligeiramente futuro pode tornar-se válido no próximo tick.
      // Não perde a amostra anterior nem publica um aviso antes dessa validação.
      final future =
          latest != null && latest.sample.location.observedAt.isAfter(now);
      if (!future) session.disconnect();
      mapOpen = false;
      setState(() {
        approach = const CollectionApproach(ApproachStatus.unavailable);
        message = future
            ? 'Aguardando o relógio alcançar a posição recebida do servidor…'
            : latest == null
            ? 'Aguardando posições do servidor…'
            : !latest.sample.collecting
            ? 'Simulação pausada ou finalizada pela plataforma.'
            : 'Sem posições recentes. Mantenha a plataforma de simulação aberta.';
      });
      return;
    }
    session.accept(latest, now);
    final pass = c.pass(currentTest!);
    final result = session.evaluate(pass: pass, citizen: matched, now: now);
    final sample = currentSample;
    final event = sample == null
        ? null
        : journey.update(
            result,
            key: '$uid/$currentTest/${sample.sample.sessionId}',
            observedAt: sample.sample.location.observedAt,
          );
    final passed = journey.stage == CollectionJourneyStage.passed;
    final alert = event != null && event != CollectionJourneyStage.passed;
    if (passed || !result.eligible) mapOpen = false;
    setState(() {
      approach = result;
      message = passed
          ? 'A coleta de hoje já passou pelo seu ponto (simulação).'
          : result.eligible
          ? (journey.stage == CollectionJourneyStage.imminent
                ? 'Caminhão simulado quase no seu ponto de coleta.'
                : 'Caminhão simulado se aproximando pela sua rua.')
          : switch (result.status) {
              ApproachStatus.alreadyPassed =>
                'Confirmando a passagem pelo seu ponto de coleta…',
              ApproachStatus.tooFar =>
                'O caminhão simulado ainda está distante pelo percurso.',
              ApproachStatus.notAdvancing =>
                'Aguardando avanço confirmado em direção a você.',
              _ =>
                'Simulação pausada, finalizada ou sem posições recentes e seguras.',
            };
      if (alert) alerted = true;
      if (alert) alerts++;
    });
    if (alert && permission) {
      unawaited(
        notifications.showApproach(stage: event.name).catchError((_) => false),
      );
    }
  }

  Future<void> testNotification() async {
    try {
      final granted = await notifications.requestPermission();
      final shown = granted && await notifications.showDeviceTest();
      if (mounted) {
        setState(() {
          permission = granted;
          message = shown
              ? 'Notificação de verificação enviada ao Android.'
              : 'Notificações não autorizadas. O aviso dentro do aplicativo continua disponível.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => message = 'Notificação do Android indisponível neste aparelho.',
        );
      }
    }
  }

  @override
  void dispose() {
    generation++;
    feed?.cancel();
    auth?.cancel();
    clock?.cancel();
    gpsTimer?.cancel();
    code.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Teste de proximidade')),
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'SIMULAÇÃO • mantenha o aplicativo aberto',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const Text(
            'Caminhão fictício controlado pela administração. O teste usa seu ponto de coleta salvo; se não houver ponto, usa o GPS deste aparelho. Não libera alertas operacionais.',
          ),
          TextField(
            controller: code,
            enabled: !connected && !connecting,
            decoration: const InputDecoration(labelText: 'Código do teste'),
          ),
          FilledButton(
            onPressed: connecting
                ? null
                : connected
                ? () => disconnect('Teste desconectado.')
                : connect,
            child: Text(connected ? 'Desconectar' : 'Conectar ao teste'),
          ),
          TextButton(
            onPressed: testNotification,
            child: const Text('Testar notificação do aparelho'),
          ),
          if (connecting) const LinearProgressIndicator(),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: approach.eligible
                  ? Colors.green.shade100
                  : Colors.grey.shade100,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(message),
          ),
          if (pickup != null)
            const Text(
              'Referência dos avisos: seu ponto de coleta salvo (simulação).',
            ),
          if (pickup == null && position != null) ...[
            SelectableText(
              'Minha posição: ${position!.latitude.toStringAsFixed(6)}, ${position!.longitude.toStringAsFixed(6)}',
            ),
            Text('Precisão GPS: ${position!.accuracy.round()} m'),
          ],
          Text('Avisos de proximidade neste teste: $alerts'),
          if (!permission && connected)
            const Text(
              'Notificação do Android desativada; aviso na tela disponível.',
            ),
          if (approach.eligible &&
              journey.stage != CollectionJourneyStage.passed)
            FilledButton.icon(
              onPressed: () => setState(() => mapOpen = !mapOpen),
              icon: Icon(
                mapOpen ? Icons.map_outlined : Icons.local_shipping_outlined,
              ),
              label: Text(
                mapOpen ? 'Fechar acompanhamento' : 'Acompanhar caminhão',
              ),
            ),
          if (mapOpen &&
              journey.stage != CollectionJourneyStage.passed &&
              approach.eligible &&
              collectionPoint != null &&
              truck != null &&
              course != null) ...[
            Text(
              'Distância pelo percurso: ${approach.distanceAlongStreet!.round()} m • laranja: percurso; verde: caminhão; azul: seu ponto',
            ),
            SizedBox(
              height: 330,
              child: GoogleMap(
                initialCameraPosition: CameraPosition(
                  target: collectionPoint!,
                  zoom: 16,
                ),
                markers: {
                  Marker(
                    markerId: const MarkerId('morador'),
                    position: collectionPoint!,
                    icon: BitmapDescriptor.defaultMarkerWithHue(
                      BitmapDescriptor.hueAzure,
                    ),
                    infoWindow: const InfoWindow(title: 'Meu ponto de coleta'),
                  ),
                  Marker(
                    markerId: const MarkerId('simulado'),
                    position: truck!,
                    icon: BitmapDescriptor.defaultMarkerWithHue(
                      BitmapDescriptor.hueGreen,
                    ),
                    infoWindow: const InfoWindow(title: 'Caminhão simulado'),
                  ),
                },
                polylines: {
                  Polyline(
                    polylineId: const PolylineId('teste'),
                    points: course!.points,
                    color: Colors.orange,
                    width: 5,
                  ),
                },
                myLocationEnabled: false,
                myLocationButtonEnabled: false,
                mapToolbarEnabled: false,
              ),
            ),
          ],
          const SizedBox(height: 12),
          const Text(
            'O aviso depende do ponto salvo na rua atendida (ou de GPS preciso, se não houver ponto), avanço pelo percurso e catálogo manual de ruas conferido. Posições ambíguas, antigas ou de rua vizinha não disparam aviso. Esta validação inicial não libera alertas operacionais.',
          ),
        ],
      ),
    ),
  );
}
