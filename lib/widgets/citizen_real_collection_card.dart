import 'citizen_ui.dart';
import 'citizen_live_map_frame.dart';
import '../screens/citizen_feedback_screen.dart';
import '../services/citizen_experience_store.dart';
import 'citizen_alternative_pickup_notice.dart';
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../features/citizen/data/operational_collection_link.dart';
import '../features/citizen/data/collection_feedback_repository.dart';
import '../features/citizen/data/collection_execution_event.dart';
import '../features/citizen/data/public_collection_execution_feed.dart';
import '../features/citizen/data/public_collection_feed.dart';
import '../features/citizen/data/public_collection_sample.dart';
import '../features/citizen/domain/citizen_approach_session.dart';
import '../features/citizen/domain/collection_approach.dart';
import '../features/citizen/domain/collection_journey.dart';
import '../features/tracking/domain/models/telemetry_point.dart';

/// Primeiro plano apenas. Vínculo e ponto são aprovados pela administração.
class CitizenRealCollectionCard extends StatelessWidget {
  const CitizenRealCollectionCard({super.key});
  @override
  Widget build(BuildContext context) {
    String? uid;
    try {
      uid = FirebaseAuth.instance.currentUser?.uid;
    } catch (_) {
      return const SizedBox.shrink();
    }
    if (uid == null) return const SizedBox.shrink();
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('vinculos_moradores')
          .doc(uid)
          .snapshots(),
      builder: (context, snapshot) {
        final entries = snapshot.data?.data()?['atendimentos'];
        if (entries is! Map || entries.isEmpty) {
          return const _CitizenRealPassCard();
        }
        return Column(
          children: [
            for (final entry in entries.entries)
              if (entry.value is Map && entry.value['passagensIds'] is List)
                for (final passId in entry.value['passagensIds'])
                  if (passId is String)
                    _CitizenRealPassCard(
                      key: ValueKey('$uid:${entry.key}:$passId'),
                      routeId: entry.key as String,
                      passId: passId,
                    ),
          ],
        );
      },
    );
  }
}

class _CitizenRealPassCard extends StatefulWidget {
  const _CitizenRealPassCard({super.key, this.routeId, this.passId});
  final String? routeId, passId;
  @override
  State<_CitizenRealPassCard> createState() =>
      _CitizenRealCollectionCardState();
}

class _CitizenRealCollectionCardState extends State<_CitizenRealPassCard>
    with WidgetsBindingObserver {
  static const channel = MethodChannel('br.com.rotalimpa/notificacoes');
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? binding;
  StreamSubscription<PublicCollectionSample?>? feed;
  StreamSubscription<CollectionExecutionEvent?>? executionFeed;
  StreamSubscription<User?>? auth;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? profile;
  LatLng? profilePoint;
  GoogleMapController? mapController;
  final session = CitizenApproachSession();
  CollectionJourney journey = CollectionJourney();
  OperationalCollectionLink? link;
  CollectionStreetPass? pass;
  LatLng? pickup;
  PublicCollectionSample? sample;
  CollectionExecutionEvent? execution;
  String? uid;
  String message = 'Aguardando associação do seu ponto de coleta à linha.';
  bool foreground = true, permission = false;
  bool feedbackSaving = false;
  CollectionFeedbackAnswer? feedbackAnswer;
  String? feedbackSessionId, feedbackRevision, feedbackError;
  double pickupAccuracy = 15;
  int generation = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    auth = FirebaseAuth.instance.authStateChanges().listen(connect);
    unawaited(checkPermission());
  }

  void clear() {
    generation++;
    feed?.cancel();
    feed = null;
    executionFeed?.cancel();
    executionFeed = null;
    session.reset();
    journey = CollectionJourney();
    link = null;
    pass = null;
    pickup = null;
    sample = null;
    execution = null;
    feedbackAnswer = null;
    feedbackSessionId = null;
    feedbackRevision = null;
    feedbackError = null;
  }

  Future<void> connect(User? user) async {
    clear();
    final g = generation;
    await binding?.cancel();
    await profile?.cancel();
    if (!mounted || g != generation) return;
    uid = user?.uid;
    if (uid == null || !mounted) return;
    profilePoint = null;
    profile = FirebaseFirestore.instance
        .collection('usuarios')
        .doc(uid)
        .snapshots(includeMetadataChanges: true)
        .listen(
          (s) {
            profilePoint = null;
            try {
              final point = s.data()?['endereco']?['pontoColeta'];
              if (!s.metadata.isFromCache &&
                  !s.metadata.hasPendingWrites &&
                  point is Map) {
                profilePoint = LatLng(
                  (point['latitude'] as num).toDouble(),
                  (point['longitude'] as num).toDouble(),
                );
              }
            } catch (_) {
              profilePoint = null;
            }
            if (mounted && link != null) evaluate();
          },
          onError: (Object _) {
            profilePoint = null;
            if (mounted) evaluate();
          },
        );
    binding = FirebaseFirestore.instance
        .collection('vinculos_moradores')
        .doc(uid)
        .snapshots(includeMetadataChanges: true)
        .listen(
          (s) {
            try {
              if (!s.exists ||
                  s.metadata.isFromCache ||
                  s.metadata.hasPendingWrites) {
                clear();
                setState(
                  () => message =
                      'Aguardando associação do seu ponto de coleta à linha.',
                );
                return;
              }
              final source = s.data()!;
              final selected = widget.routeId == null
                  ? null
                  : (source['atendimentos'] as Map?)?[widget.routeId];
              final d = <String, dynamic>{
                ...source,
                if (selected is Map) 'configuracao': selected['configuracao'],
                if (widget.passId != null) 'passagemId': widget.passId,
              };
              if (widget.routeId != null && selected == null) {
                throw const FormatException('Associação removida.');
              }
              final unchanged =
                  link?.revision == (d['configuracao'] as Map?)?['revisao'] &&
                  pass?.id == d['passagemId'] &&
                  pickup?.latitude == (d['pontoColeta'] as Map?)?['latitude'] &&
                  pickup?.longitude == (d['pontoColeta'] as Map?)?['longitude'];
              if (unchanged && d['aprovado'] == true) {
                evaluate();
                return;
              }
              clear();
              if (d['aprovado'] != true ||
                  d['moradorUid'] != uid ||
                  d['configuracao'] is! Map) {
                throw const FormatException('Associação pendente.');
              }
              link = OperationalCollectionLink.fromMap(
                Map<String, dynamic>.from(d['configuracao']),
              );
              pass = link!.matcher.passes.singleWhere(
                (p) => p.id == d['passagemId'],
              );
              final p = d['pontoColeta'] as Map;
              pickupAccuracy = (p['precisao'] as num).toDouble();
              if (!pickupAccuracy.isFinite ||
                  pickupAccuracy <= 0 ||
                  pickupAccuracy > 15) {
                throw const FormatException('Margem do ponto não aprovada.');
              }
              pickup = LatLng(
                (p['latitude'] as num).toDouble(),
                (p['longitude'] as num).toDouble(),
              );
              final match = link!.matcher.match(
                TelemetryPoint(
                  latitude: pickup!.latitude,
                  longitude: pickup!.longitude,
                  accuracy: pickupAccuracy,
                  timestamp: DateTime.now(),
                ),
                DateTime.now(),
                activePassId: pass!.id,
              );
              if (match == null || !pass!.serves(pickup!)) {
                throw const FormatException('Ponto sem rua confirmada.');
              }
              final g = generation;
              executionFeed = PublicCollectionExecutionFeed()
                  .watch(link!.publicId)
                  .listen(
                    (update) {
                      if (!mounted ||
                          g != generation ||
                          FirebaseAuth.instance.currentUser?.uid != uid) {
                        return;
                      }
                      execution = update;
                      evaluate();
                    },
                    onError: (Object _) {
                      if (mounted && g == generation) {
                        execution = null;
                        evaluate();
                      }
                    },
                  );
              feed = PublicCollectionFeed()
                  .watch(link!.publicId, includeInactiveStatus: true)
                  .listen(
                    (update) {
                      if (!mounted ||
                          g != generation ||
                          FirebaseAuth.instance.currentUser?.uid != uid) {
                        return;
                      }
                      sample = update;
                      evaluate();
                    },
                    onError: (Object _) {
                      if (mounted && g == generation) {
                        sample = null;
                        session.disconnect();
                        setState(
                          () => message =
                              'Não foi possível consultar o caminhão. Confira a conexão.',
                        );
                      }
                    },
                  );
            } catch (_) {
              clear();
              if (mounted) {
                setState(
                  () => message =
                      'Seu ponto de coleta aguarda revisão da administração.',
                );
              }
            }
          },
          onError: (Object _) {
            clear();
            if (mounted) {
              setState(
                () =>
                    message = 'Não foi possível consultar sua linha de coleta.',
              );
            }
          },
        );
  }

  void evaluate() {
    if (sample != null && !_acceptedSession(sample!.sample.sessionId)) {
      sample = null;
      session.disconnect();
    }
    final now = DateTime.now(),
        l = link,
        p = pass,
        point = pickup,
        current = sample;
    if (point != null && profilePoint != point) {
      session.disconnect();
      sample = null;
      if (mounted) {
        setState(
          () => message =
              'Seu ponto de coleta mudou e precisa de nova associação.',
        );
      }
      return;
    }
    if (!foreground ||
        l == null ||
        p == null ||
        point == null ||
        !l.available(now)) {
      session.disconnect();
      if (mounted) {
        setState(() => message = 'Aguardando o próximo dia de coleta.');
      }
      return;
    }
    final activeExecution = execution;
    if (current != null &&
        current.sample.sessionId != activeExecution?.sessionId) {
      journey.select('${current.sample.sessionId}:${p.revision}:${p.id}');
    } else if (activeExecution != null &&
        activeExecution.revision == l.revision &&
        activeExecution.onOperationalDay(now)) {
      journey.select('${activeExecution.sessionId}:${p.revision}:${p.id}');
    } else if (current != null) {
      journey.select('${current.sample.sessionId}:${p.revision}:${p.id}');
    }
    session.accept(current, now);
    if (_executionEnded(now)) {
      session.disconnect();
      setState(
        () => message = journey.stage == CollectionJourneyStage.passed
            ? 'O caminhão da coleta de hoje já passou pelo seu ponto. Conte como foi.'
            : 'A execução desta linha foi encerrada. A passagem no seu ponto ainda não foi confirmada.',
      );
      return;
    }
    if (activeExecution != null &&
        activeExecution.revision == l.revision &&
        activeExecution.activeAt(now) &&
        (current == null ||
            current.sample.sessionId == activeExecution.sessionId) &&
        journey.stage == CollectionJourneyStage.waiting) {
      final started = journey.update(
        const CollectionApproach(ApproachStatus.tooFar),
        key: '${activeExecution.sessionId}:${p.revision}:${p.id}',
        observedAt: activeExecution.startedAt,
      );
      if (started != null) {
        unawaited(
          notify(
            started,
            sessionId: activeExecution.sessionId,
            revision: activeExecution.revision,
          ),
        );
      }
    }
    if (current == null) {
      setState(
        () => message = journey.stage == CollectionJourneyStage.passed
            ? 'O caminhão da coleta de hoje já passou pelo seu ponto.'
            : journey.stage == CollectionJourneyStage.started
            ? 'O caminhão iniciou a rota que atende ao seu ponto.'
            : journey.stage == CollectionJourneyStage.waiting
            ? 'Coleta prevista hoje. Aguardando o início ou uma posição recente do caminhão.'
            : 'Acompanhamento temporariamente indisponível. Aguardando uma posição recente.',
      );
      return;
    }
    if (!current.availableAt(now)) {
      session.disconnect();
      setState(
        () => message = journey.stage == CollectionJourneyStage.passed
            ? 'O caminhão da coleta de hoje já passou pelo seu ponto.'
            : !current.statusAvailableAt(now)
            ? 'Acompanhamento temporariamente indisponível. Aguardando uma posição recente.'
            : current.status == 'pausado'
            ? 'A coleta está pausada. Os avisos retomam quando o caminhão voltar à operação.'
            : 'A execução desta linha foi encerrada. A passagem no seu ponto ainda não foi confirmada.',
      );
      return;
    }
    final citizen = MatchedCollectionPosition(
      position: point,
      accuracy: pickupAccuracy,
      observedAt: now,
      passId: p.id,
      streetId: p.streetId,
      revision: p.revision,
      confirmed: true,
    );
    final result = session.evaluate(pass: p, citizen: citizen, now: now);
    final observedPass = l.matcher.passes.indexWhere(
      (v) =>
          v.id == current.sample.location.passId &&
          v.streetId == current.sample.location.streetId &&
          v.revision == current.sample.location.revision,
    );
    final targetPass = l.matcher.passes.indexWhere((v) => v.id == p.id);
    if (journey.stage == CollectionJourneyStage.waiting &&
        observedPass >= 0 &&
        observedPass <= targetPass &&
        current.sample.location.revision == l.revision) {
      // A primeira posição confirmada da execução antecede os avisos de proximidade.
      final started = journey.update(
        const CollectionApproach(ApproachStatus.tooFar),
        key: '${current.sample.sessionId}:${p.revision}:${p.id}',
        observedAt: current.sample.location.observedAt,
      );
      if (started != null) {
        unawaited(
          notify(
            started,
            sessionId: current.sample.sessionId,
            revision: current.sample.location.revision,
          ),
        );
      }
    }
    final stage = journey.update(
      observedPass > targetPass && targetPass >= 0
          ? const CollectionApproach(ApproachStatus.alreadyPassed, -31)
          : result,
      key: '${current.sample.sessionId}:${p.revision}:${p.id}',
      observedAt: current.sample.location.observedAt,
    );
    setState(
      () => message = switch (journey.stage) {
        CollectionJourneyStage.waiting =>
          'Aguardando confirmação do caminhão na rua atendida.',
        CollectionJourneyStage.started =>
          'O caminhão iniciou a rota que atende ao seu ponto.',
        CollectionJourneyStage.approaching =>
          'O caminhão está se aproximando. O acompanhamento em tempo real já está disponível.',
        CollectionJourneyStage.imminent =>
          'Prepare seu lixo: o caminhão passará em breve pelo seu ponto.',
        CollectionJourneyStage.passed =>
          'O caminhão da coleta de hoje já passou pelo seu ponto. Conte como foi.',
      },
    );
    if (stage == CollectionJourneyStage.passed) {
      feedbackSessionId = current.sample.sessionId;
      feedbackRevision = current.sample.location.revision;
    }
    if (stage != null) {
      unawaited(
        notify(
          stage,
          sessionId: current.sample.sessionId,
          revision: current.sample.location.revision,
        ),
      );
    }
  }

  bool _executionEnded(DateTime now) =>
      link != null &&
      execution?.completedAt(
            now,
            revision: link!.revision,
            sessionId: sample?.sample.sessionId,
          ) ==
          true;

  bool _acceptedSession(String sessionId) {
    final e = execution;
    return e == null ||
        e.revision != link?.revision ||
        !e.onOperationalDay(DateTime.now()) ||
        e.acceptsSampleSession(sessionId);
  }

  Future<void> sendFeedback(CollectionFeedbackAnswer answer) async {
    final residentUid = uid,
        routeId = link?.routeId,
        passId = pass?.id,
        sessionId = feedbackSessionId,
        revision = feedbackRevision;
    if (feedbackSaving ||
        residentUid == null ||
        routeId == null ||
        passId == null ||
        sessionId == null ||
        revision == null) {
      return;
    }
    setState(() {
      feedbackSaving = true;
      feedbackError = null;
    });
    try {
      await CollectionFeedbackRepository().save(
        residentUid: residentUid,
        routeId: routeId,
        passId: passId,
        sessionId: sessionId,
        revision: revision,
        answer: answer,
      );
      if (mounted) setState(() => feedbackAnswer = answer);
    } catch (_) {
      if (mounted) {
        setState(
          () => feedbackError =
              'Não foi possível enviar agora. Tente novamente em instantes.',
        );
      }
    } finally {
      if (mounted) setState(() => feedbackSaving = false);
    }
  }

  Future<void> notify(
    CollectionJourneyStage stage, {
    required String sessionId,
    required String revision,
  }) async {
    final noticeUid = uid;
    final noticeKey =
        '$uid:$sessionId:$revision:${stage == CollectionJourneyStage.started ? link!.routeId : pass!.id}:${stage.name}';
    if (noticeUid != null) {
      try {
        await CitizenExperienceStore.instance.record(
          uid: noticeUid,
          id: noticeKey,
          stage: stage.name,
          line: link?.lineName ?? 'Sua coleta',
        );
      } catch (_) {
        /* The in-app status remains available. */
      }
    }
    if (!permission ||
        !foreground ||
        uid != noticeUid ||
        !CitizenExperienceStore.instance.enabled(stage.name)) {
      return;
    }
    try {
      await channel.invokeMethod<bool>('showCollectionAlert', {
        'stage': stage.name,
        'key': noticeKey,
      });
    } on PlatformException {
      /* A mensagem continua disponível na tela. */
    } on MissingPluginException {
      /* Prévia web sem notificações Android. */
    }
  }

  Future<void> checkPermission() async {
    try {
      permission = await channel.invokeMethod<bool>('checkPermission') == true;
    } catch (_) {
      permission = false;
    }
    if (mounted) setState(() {});
  }

  Future<void> enable() async {
    try {
      permission =
          await channel.invokeMethod<bool>('requestPermission') == true;
    } catch (_) {
      permission = false;
    }
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    if (!foreground) session.disconnect();
    if (mounted) evaluate();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    clear();
    binding?.cancel();
    profile?.cancel();
    auth?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final visible =
        foreground &&
        !_executionEnded(DateTime.now()) &&
        link?.available(DateTime.now()) == true &&
        pickup == profilePoint &&
        sample?.availableAt(DateTime.now()) == true &&
        sample?.sample.location.revision == link?.revision &&
        sample?.sample.location.passId == pass?.id &&
        (journey.stage == CollectionJourneyStage.approaching ||
            journey.stage == CollectionJourneyStage.imminent);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CitizenSectionHeading(
              icon: Icons.local_shipping_rounded,
              title: 'Sua coleta',
              subtitle: link?.lineName,
            ),
            const SizedBox(height: 12),
            const CitizenAlternativePickupNotice(),
            CitizenCollectionStatus(
              title: visible
                  ? journey.stage == CollectionJourneyStage.imminent
                        ? 'Prepare seu descarte'
                        : 'Seu caminhão está chegando'
                  : journey.stage == CollectionJourneyStage.passed
                  ? 'Passagem confirmada no seu ponto'
                  : 'Status da sua coleta',
              message: message,
              active: visible,
              urgent:
                  visible && journey.stage == CollectionJourneyStage.imminent,
              passed: journey.stage == CollectionJourneyStage.passed,
            ),
            const SizedBox(height: 12),
            if (!permission)
              OutlinedButton.icon(
                style: CitizenActionStyles.forContext(context),
                onPressed: enable,
                icon: const Icon(Icons.notifications_outlined),
                label: const Text('Ativar avisos de coleta'),
              ),
            if (visible)
              FilledButton.icon(
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (context) => SizedBox(
                    height: MediaQuery.sizeOf(context).height * .75,
                    child: StreamBuilder<PublicCollectionSample?>(
                      stream: PublicCollectionFeed().watch(link!.publicId),
                      builder: (context, snapshot) {
                        final current = snapshot.data;
                        if (current == null ||
                            _executionEnded(DateTime.now()) ||
                            !_acceptedSession(current.sample.sessionId) ||
                            current.sample.location.revision !=
                                link?.revision ||
                            !foreground ||
                            pickup != profilePoint ||
                            link?.available(DateTime.now()) != true ||
                            current.sample.location.passId != pass?.id ||
                            journey.stage == CollectionJourneyStage.passed) {
                          return const Center(
                            child: Text(
                              'Acompanhamento indisponível ou coleta já passou.',
                            ),
                          );
                        }
                        return CitizenLiveMapFrame(
                          line: link!.lineName,
                          updatedAt: current.updatedAt,
                          onPoint: () => mapController?.animateCamera(
                            CameraUpdate.newLatLngZoom(pickup!, 17),
                          ),
                          onTruck: () => mapController?.animateCamera(
                            CameraUpdate.newLatLngZoom(
                              current.sample.location.position,
                              17,
                            ),
                          ),
                          map: GoogleMap(
                            onMapCreated: (controller) =>
                                mapController = controller,
                            myLocationButtonEnabled: false,
                            mapToolbarEnabled: false,
                            initialCameraPosition: CameraPosition(
                              target: pickup!,
                              zoom: 16,
                            ),
                            polylines: {
                              for (final section in link!.matcher.passes)
                                Polyline(
                                  polylineId: PolylineId(section.id),
                                  points: section.geometry,
                                  color: Colors.orange,
                                  width: 5,
                                ),
                            },
                            markers: {
                              Marker(
                                markerId: const MarkerId('caminhao'),
                                position: current.sample.location.position,
                                icon: BitmapDescriptor.defaultMarkerWithHue(
                                  BitmapDescriptor.hueGreen,
                                ),
                              ),
                              Marker(
                                markerId: const MarkerId('coleta'),
                                position: pickup!,
                                icon: BitmapDescriptor.defaultMarkerWithHue(
                                  BitmapDescriptor.hueAzure,
                                ),
                              ),
                            },
                          ),
                        );
                      },
                    ),
                  ),
                ),
                icon: const Icon(Icons.near_me_rounded),
                label: const Text('Ver caminhão no mapa'),
              ),
            if (journey.stage == CollectionJourneyStage.passed &&
                feedbackSessionId != null) ...[
              const SizedBox(height: 18),
              const Divider(),
              const SizedBox(height: 12),
              Text(
                feedbackAnswer == null
                    ? 'Seu lixo foi coletado?'
                    : 'Obrigado pelo retorno!',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                feedbackAnswer == null
                    ? 'Sua resposta ajuda a administração a acompanhar a qualidade da coleta.'
                    : switch (feedbackAnswer!) {
                        CollectionFeedbackAnswer.collected =>
                          'Você informou que o lixo foi coletado.',
                        CollectionFeedbackAnswer.missed =>
                          'Você informou que perdeu a coleta.',
                        CollectionFeedbackAnswer.nextTime =>
                          'Você informou que deixou o descarte para a próxima coleta.',
                      },
              ),
              if (feedbackAnswer == null) ...[
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: feedbackSaving
                      ? null
                      : () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => CitizenFeedbackScreen(
                              line: link?.lineName ?? 'Sua coleta',
                              save: (answer) async {
                                await sendFeedback(answer);
                                if (feedbackAnswer != answer) {
                                  throw StateError('Envio não confirmado');
                                }
                              },
                            ),
                          ),
                        ),
                  icon: const Icon(Icons.chat_bubble_outline),
                  label: const Text('Responder sobre a coleta'),
                ),
              ],
              if (feedbackSaving) ...[
                const SizedBox(height: 12),
                const LinearProgressIndicator(),
              ],
              if (feedbackError != null) ...[
                const SizedBox(height: 8),
                Text(
                  feedbackError!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
