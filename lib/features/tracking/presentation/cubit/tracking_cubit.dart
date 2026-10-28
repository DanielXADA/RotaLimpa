import '../../../citizen/data/operational_gps_bridge.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math';
import '../../domain/models/finalization_request.dart';
import '../../data/repositories/tracking_session_store.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../../core/services/background_location_service.dart';
import '../../../../models/collection_route_model.dart';
import '../../../../models/route_history_model.dart';
import '../../../../services/road_route_service.dart';
import '../../domain/models/telemetry_point.dart';
import '../../domain/models/vehicle_telemetry.dart';
import '../../domain/repositories/i_tracking_repository.dart';
import '../../domain/services/geo_routing_service.dart';
import 'tracking_state.dart';
import '../../domain/models/daily_execution.dart';

class TrackingCubit extends Cubit<TrackingState> {
  final ITrackingRepository _repository;
  final OperationalGpsBridge? collectionBridge;
  final DailyExecutionCoordinator? executionCoordinator;
  StreamSubscription<bool>? _authorization;
  bool _dailyReserved = false;
  bool _legacyRecovered = false;
  Future<void>? _starting;
  final TrackingSessionStore? _sessionStore;
  Future<void> _sessionWrite = Future.value();
  final bool _gpsTeste;
  final IBackgroundLocationService _locationService;
  RouteHistoryModel? _finalHistory;
  bool _finalRequestSaved = false;
  final RoadRouteService _roadRouteService;
  final GeoRoutingService _geoRoutingService;

  StreamSubscription<Position>? _positionSubscription;
  Timer? _simulationTimer;
  Timer? _syncTimer;
  bool _refreshingSync = false;
  DateTime? _ultimoEnvioFirestore;
  bool _operacaoSimulada = false;
  int _indiceSimulacao = 0;
  Future<void>? _envioPendente;
  bool _primeiroGps = true;
  bool _rotaDemonstracao = false;
  bool _sessionRecoveryBlocked = false;
  CollectionRouteModel? _rotaAgendada;

  final List<TelemetryPoint> _historicoPontos = [];
  final List<LatLng> _trajetoGps = [];

  // Intervalo mínimo entre gravações no Firestore (Efeito Uber - 5 segundos)
  static const Duration _intervaloEnvioFirestore = Duration(seconds: 5);

  TrackingCubit({
    required ITrackingRepository repository,
    this.collectionBridge,
    this.executionCoordinator,
    TrackingSessionStore? sessionStore,
    bool gpsTeste = const bool.fromEnvironment('ROTALIMPA_GPS_TEST'),
    required IBackgroundLocationService locationService,
    RoadRouteService? roadRouteService,
    GeoRoutingService? geoRoutingService,
  }) : _repository = repository,
       _sessionStore = sessionStore,
       _gpsTeste = kDebugMode && gpsTeste,
       _locationService = locationService,

       _roadRouteService = roadRouteService ?? RoadRouteService(),
       _geoRoutingService = geoRoutingService ?? const GeoRoutingService(),
       super(const TrackingState());

  // ============================================================
  // INICIALIZAÇÃO DA ROTA
  // ============================================================

  Future<void> inicializarRota({
    CollectionRouteModel? rotaModel,
    Map<String, String>? rotaInicial,
  }) async {
    _sessionRecoveryBlocked = false;
    _rotaDemonstracao = rotaModel?.possuiPontosFixos != true;
    _rotaAgendada = rotaModel;
    final bairro = rotaModel?.bairro ?? rotaInicial?['bairro'] ?? 'Centro';
    final tempo =
        rotaModel?.tempoEstimado ?? rotaInicial?['tempo'] ?? '2h30min';
    final motorista =
        rotaModel?.motorista ?? rotaInicial?['motorista'] ?? 'Motorista';
    final veiculo = rotaModel?.veiculo ?? rotaInicial?['veiculo'] ?? 'Caminhão';
    final turno = rotaModel?.turno ?? rotaInicial?['turno'] ?? 'Turno';
    final rotaId = rotaModel?.id ?? 'rota_local';
    if (!_rotaDemonstracao) await collectionBridge?.bind(rotaId);

    emit(
      state.copyWith(
        status: TrackingStatus.loading,
        bairro: bairro,
        tempoEstimado: tempo,
        motorista: motorista,
        motoristaEmail:
            rotaModel?.emailMotorista ?? rotaInicial?['email'] ?? '',
        veiculo: veiculo,
        turno: turno,
        rotaId: rotaId,
      ),
    );

    try {
      if (await recuperarSessaoSalva()) {
        _watchAuthorization();
        _iniciarSincronizacaoPeriodica();
        return;
      }
      final position = await _determinarPosicao();
      final localAtual = LatLng(position.latitude, position.longitude);

      List<LatLng> rota;

      if (rotaModel?.possuiPontosFixos == true) {
        final pontosFixos = rotaModel!.pontos;
        rota = pontosFixos.map((p) => LatLng(p.latitude, p.longitude)).toList();

        if (pontosFixos.length >= 2) {
          emit(state.copyWith(calculandoRotaReal: true));
          try {
            final rotaReal = await _roadRouteService.calcularRotaPelasRuas(
              pontosFixos,
            );
            if (rotaReal.length >= 2) {
              rota = rotaReal;
            }
          } catch (e) {
            debugPrint(
              'Erro ao calcular rota pelas ruas (usando fallback): $e',
            );
          } finally {
            emit(state.copyWith(calculandoRotaReal: false));
          }
        }
      } else {
        rota = _geoRoutingService.gerarRotaTestePorBairro(localAtual, bairro);
      }

      final rotaDetalhada = _geoRoutingService.detalharRota(rota);
      final posicaoInicial = localAtual;
      final pontosConcluidos = List.filled(rotaDetalhada.length, false);

      final validacao = _geoRoutingService.validarPontoNaRota(
        pontoAtual: posicaoInicial,
        rotaDetalhada: rotaDetalhada,
        pontosConcluidosAtuais: pontosConcluidos,
        ultimoIndiceValidado: -1,
      );

      _trajetoGps.clear();
      _trajetoGps.add(posicaoInicial);

      emit(
        state.copyWith(
          status: TrackingStatus.initial,
          posicaoAtual: posicaoInicial,
          rotaDetalhada: rotaDetalhada,
          pontosConcluidos: pontosConcluidos,
          ultimoIndiceValidado: -1,
          progresso: 0.0,
          isPercursoTeste: _rotaDemonstracao || _gpsTeste,
          desvioDetectado: validacao.foraDaRota,
          cameraFollowTick: state.cameraFollowTick + 1,
        ),
      );
      _iniciarSincronizacaoPeriodica();
      _watchAuthorization();
      if (_gpsTeste) {
        debugPrint('ROTALIMPA_GPS_TEST_READY');
        await iniciarRastreamento();
      }
    } catch (e) {
      emit(
        state.copyWith(
          status: TrackingStatus.error,
          errorMessage: e.toString(),
          calculandoRotaReal: false,
        ),
      );
      _sessionRecoveryBlocked = true;
    }
  }

  // ============================================================
  // RASTREAMENTO GPS EM TEMPO REAL
  // ============================================================

  Future<void> alternarRastreamento() async {
    if (state.isFinalizando || state.status == TrackingStatus.completed) return;
    if (state.status == TrackingStatus.tracking ||
        state.status == TrackingStatus.deviated) {
      await pausarRastreamento();
    } else if (state.isSimulando) {
      await simularPercurso(retomar: true);
    } else {
      await iniciarRastreamento();
    }
  }

  Future<void> iniciarRastreamento() =>
      _starting ??= _startTracking().whenComplete(() => _starting = null);

  DailyExecution? get _daily =>
      _rotaAgendada?.escalaId == null || state.inicioRota == null
      ? null
      : DailyExecution(route: _rotaAgendada!, start: state.inicioRota!);

  void _watchAuthorization() {
    final route = _rotaAgendada;
    if (executionCoordinator == null ||
        route?.escalaId == null ||
        _rotaDemonstracao ||
        _gpsTeste) {
      return;
    }
    unawaited(_authorization?.cancel());
    _authorization = executionCoordinator!.authorization(route!).listen((
      allowed,
    ) {
      if (!allowed) unawaited(_revoke());
    });
  }

  Future<void> _revoke() async {
    if (isClosed || state.autorizacaoRevogada) return;
    emit(
      state.copyWith(
        autorizacaoRevogada: true,
        status: TrackingStatus.paused,
        errorMessage:
            'Sua escala foi cancelada ou alterada. GPS interrompido; o progresso foi preservado. Volte às escalas ou solicite revisão.',
      ),
    );
    _simulationTimer?.cancel();
    await _positionSubscription?.cancel();
    _positionSubscription = null;
    await _locationService.stopService();
    await collectionBridge?.stop();
    await salvarSessaoAtual();
  }

  Future<void> _pauseDaily() async {
    final daily = _daily;
    if (!_dailyReserved || daily == null || state.autorizacaoRevogada) return;
    try {
      await executionCoordinator?.pause(daily);
    } catch (_) {
      if (!isClosed) {
        emit(
          state.copyWith(
            syncErrorMessage:
                'GPS parado. A pausa ainda não foi confirmada no servidor; a coleta continua reservada. Reconecte para continuar.',
          ),
        );
      }
    }
  }

  Future<void> _startTracking() async {
    if (state.autorizacaoRevogada || isClosed) return;
    if (state.finalizacaoPendente) {
      emit(
        state.copyWith(
          errorMessage:
              'O encerramento está salvo. Aguarde a confirmação antes de retomar GPS.',
        ),
      );
      return;
    }
    if (_sessionRecoveryBlocked || state.rotaDetalhada.isEmpty) {
      emit(
        state.copyWith(
          errorMessage:
              'Não foi possível recuperar a coleta com segurança. Reabra a rota ou solicite revisão.',
        ),
      );
      return;
    }
    if (!(_rotaAgendada?.disponivelEm(DateTime.now()) ?? true)) {
      emit(
        state.copyWith(
          errorMessage: 'Esta rota não está disponível para coleta hoje.',
        ),
      );
      return;
    }
    if (state.isFinalizando || state.status == TrackingStatus.completed) return;
    if (_rotaAgendada?.recorrente == true &&
        state.inicioRota != null &&
        !_mesmoDia(state.inicioRota!, DateTime.now())) {
      emit(
        state.copyWith(
          errorMessage:
              'Esta coleta começou em outro dia. Encerre a coleta anterior antes de iniciar a próxima.',
        ),
      );
      return;
    }
    _simulationTimer?.cancel();
    await _positionSubscription?.cancel();

    final estavaSimulando = state.isSimulando;
    final inicio = estavaSimulando
        ? DateTime.now()
        : state.inicioRota ?? DateTime.now();
    if (estavaSimulando) {
      _historicoPontos.clear();
      _trajetoGps.clear();
      _ultimoEnvioFirestore = null;
      emit(
        state.copyWith(
          distanciaTotalMetros: 0,
          pontosGpsRegistrados: 0,
          pontosConcluidos: List.filled(state.rotaDetalhada.length, false),
          ultimoIndiceValidado: -1,
          progresso: 0,
        ),
      );
    }
    _operacaoSimulada = _rotaDemonstracao || _gpsTeste;

    try {
      if (executionCoordinator != null && !_operacaoSimulada) {
        if (_rotaAgendada?.escalaId == null) {
          throw StateError(
            'Esta rota precisa de uma escala válida antes de iniciar. Atualize suas escalas.',
          );
        }
        emit(
          state.copyWith(
            iniciando: true,
            inicioRota: inicio,
            status: TrackingStatus.paused,
          ),
        );
        // Persist the identity before a network operation whose outcome may be unknown.
        if (!await salvarSessaoAtual()) return;
        await executionCoordinator!.start(_daily!);
        _dailyReserved = true;
        if (state.autorizacaoRevogada || isClosed) return;
        if (!await salvarSessaoAtual()) {
          await _pauseDaily();
          return;
        }
      }
      _primeiroGps = true;
      await _locationService.startService();
      if (state.autorizacaoRevogada || isClosed) {
        await _locationService.stopService();
        return;
      }

      _positionSubscription = _locationService.positionStream.listen(
        _processarNovaPosicaoGps,
        onError: (e) {
          emit(
            state.copyWith(
              status: TrackingStatus.error,
              errorMessage: 'Erro no sinal de GPS: $e',
            ),
          );
        },
      );

      emit(
        state.copyWith(
          status: TrackingStatus.tracking,
          isSimulando: false,
          isPercursoTeste: _rotaDemonstracao || _gpsTeste,
          inicioRota: inicio,
          sessaoRecuperada: false,
          limparFimRota: true,
        ),
      );
      await collectionBridge?.start(
        '${state.rotaId}_${inicio.millisecondsSinceEpoch}',
        simulatedOperation: _rotaDemonstracao || _gpsTeste,
      );
      if (_sessionStore != null && !await salvarSessaoAtual()) {
        await pausarRastreamento();
      }
    } catch (e) {
      await _locationService.stopService();
      await _pauseDaily();
      if (isClosed) return;
      emit(
        state.copyWith(
          status: TrackingStatus.error,
          errorMessage: e is StateError
              ? e.message.toString()
              : 'Não foi possível confirmar o início da coleta. Verifique a conexão e tente novamente. O GPS permanece parado.',
        ),
      );
    } finally {
      if (!isClosed) {
        emit(
          state.copyWith(iniciando: false, errorMessage: state.errorMessage),
        );
      }
    }
  }

  Future<void> pausarRastreamento() async {
    _simulationTimer?.cancel();
    _simulationTimer = null;
    await _positionSubscription?.cancel();
    _positionSubscription = null;
    await _locationService.stopService();
    await collectionBridge?.stop();

    emit(state.copyWith(status: TrackingStatus.paused));
    if (_sessionStore != null) await salvarSessaoAtual();
    await _pauseDaily();
  }

  void _processarNovaPosicaoGps(Position pos) {
    if (state.isFinalizando || state.autorizacaoRevogada) return;
    if (state.status != TrackingStatus.tracking &&
        state.status != TrackingStatus.deviated) {
      return;
    }

    final novaPosicao = LatLng(pos.latitude, pos.longitude);
    _atualizarTelemetria(
      novaPosicao: novaPosicao,
      speed: pos.speed,
      heading: pos.heading,
      accuracy: pos.accuracy,
      observedAt: pos.timestamp,
      mocked: pos.isMocked,
      contarDeslocamento: !_primeiroGps,
      animarCamera: true,
    );
    _primeiroGps = false;
    if (_gpsTeste) {
      debugPrint('ROTALIMPA_GPS_TEST_POSITION');
    }
  }

  // ============================================================
  // SIMULAÇÃO DO PERCURSO
  // ============================================================

  Future<void> simularPercurso({bool retomar = false}) async {
    await collectionBridge?.stop();
    if (state.isFinalizando || state.status == TrackingStatus.completed) return;
    if (state.finalizacaoPendente ||
        _sessionRecoveryBlocked ||
        state.rotaDetalhada.isEmpty) {
      return;
    }
    if (state.inicioRota != null && !state.isPercursoTeste) {
      emit(
        state.copyWith(
          errorMessage:
              'Finalize a coleta atual antes de iniciar uma simulação.',
        ),
      );
      return;
    }

    await _positionSubscription?.cancel();
    _positionSubscription = null;
    _simulationTimer?.cancel();
    await _locationService.stopService();
    if (isClosed) return;
    _operacaoSimulada = true;
    if (!retomar) {
      _indiceSimulacao = 0;
      _historicoPontos.clear();
      _ultimoEnvioFirestore = null;

      final posicaoInicial = state.rotaDetalhada.first;
      _trajetoGps.clear();
      _trajetoGps.add(posicaoInicial);

      emit(
        state.copyWith(
          status: TrackingStatus.tracking,
          isSimulando: true,
          isPercursoTeste: true,
          inicioRota: DateTime.now(),
          limparFimRota: true,
          distanciaTotalMetros: 0.0,
          pontosGpsRegistrados: 0,
          pontosConcluidos: List.filled(state.rotaDetalhada.length, false),
          ultimoIndiceValidado: -1,
          progresso: 0.0,
          desvioDetectado: false,
          posicaoAtual: posicaoInicial,
          cameraFollowTick: state.cameraFollowTick + 1,
        ),
      );
    } else {
      emit(state.copyWith(status: TrackingStatus.tracking));
    }

    _simulationTimer = Timer.periodic(const Duration(milliseconds: 500), (
      timer,
    ) {
      if (_indiceSimulacao >= state.rotaDetalhada.length) {
        final todosConcluidos = List.filled(state.rotaDetalhada.length, true);

        emit(
          state.copyWith(
            pontosConcluidos: todosConcluidos,
            ultimoIndiceValidado: state.rotaDetalhada.length - 1,
            progresso: 1.0,
            desvioDetectado: false,
            fimRota: DateTime.now(),
            status: TrackingStatus.paused,
            isSimulando: true,
          ),
        );
        _atualizarTelemetria(
          novaPosicao: state.rotaDetalhada.last,
          animarCamera: true,
        );

        timer.cancel();
        return;
      }

      final ponto = state.rotaDetalhada[_indiceSimulacao];
      final animar = _indiceSimulacao % 6 == 0;

      _atualizarTelemetria(novaPosicao: ponto, animarCamera: animar);

      _indiceSimulacao++;
    });
  }

  // ============================================================
  // ATUALIZAÇÃO DA TELEMETRIA E HODÔMETRO
  // ============================================================

  void _atualizarTelemetria({
    required LatLng novaPosicao,
    double speed = 0.0,
    double heading = 0.0,
    double accuracy = 0.0,
    bool animarCamera = false,
    bool contarDeslocamento = true,
    DateTime? observedAt,
    bool mocked = false,
  }) {
    final posicaoAnterior = state.posicaoAtual;
    double distanciaAcumulada = state.distanciaTotalMetros;

    if (posicaoAnterior != null && contarDeslocamento) {
      final delta = Geolocator.distanceBetween(
        posicaoAnterior.latitude,
        posicaoAnterior.longitude,
        novaPosicao.latitude,
        novaPosicao.longitude,
      );

      // Filtro de jitter: incrementa hodômetro se movimentação >= 5m
      if (delta >= 5) {
        distanciaAcumulada += delta;
        _trajetoGps.add(novaPosicao);
      }
    }

    final validacao = _geoRoutingService.validarPontoNaRota(
      pontoAtual: novaPosicao,
      rotaDetalhada: state.rotaDetalhada,
      pontosConcluidosAtuais: state.pontosConcluidos,
      ultimoIndiceValidado: state.ultimoIndiceValidado,
    );

    final telemetryPoint = TelemetryPoint(
      latitude: novaPosicao.latitude,
      longitude: novaPosicao.longitude,
      speed: speed,
      heading: heading,
      accuracy: accuracy,
      timestamp: observedAt ?? DateTime.now(),
    );
    _historicoPontos.add(telemetryPoint);

    emit(
      state.copyWith(
        posicaoAnterior: posicaoAnterior,
        posicaoAtual: novaPosicao,
        speed: speed,
        heading: heading,
        distanciaTotalMetros: distanciaAcumulada,
        pontosGpsRegistrados: _historicoPontos.length,
        pontosConcluidos: validacao.pontosConcluidos,
        ultimoIndiceValidado: validacao.ultimoIndiceValidado,
        progresso: validacao.progresso,
        desvioDetectado: validacao.foraDaRota,
        cameraFollowTick: animarCamera
            ? state.cameraFollowTick + 1
            : state.cameraFollowTick,
      ),
    );

    if (!_operacaoSimulada) {
      collectionBridge?.resume();
      collectionBridge?.accept(
        telemetryPoint,
        '${state.rotaId}_${state.inicioRota?.millisecondsSinceEpoch ?? 0}',
        simulatedOperation:
            _rotaDemonstracao ||
            _gpsTeste ||
            state.isPercursoTeste ||
            observedAt == null,
        mockedGps: mocked,
      );
      unawaited(salvarSessaoAtual());
      _envioPendente ??= _enviarTelemetriaAoFirestore(
        novaPosicao: novaPosicao,
        speed: speed,
        heading: heading,
      ).whenComplete(() => _envioPendente = null);
      unawaited(_envioPendente);
    }
  }

  Future<void> _enviarTelemetriaAoFirestore({
    required LatLng novaPosicao,
    required double speed,
    required double heading,
  }) async {
    final agora = DateTime.now();
    if (_ultimoEnvioFirestore != null &&
        agora.difference(_ultimoEnvioFirestore!) < _intervaloEnvioFirestore) {
      return;
    }

    _ultimoEnvioFirestore = agora;

    final telemetria = VehicleTelemetry(
      veiculoId: state.veiculo,
      motoristaEmail: state.motoristaEmail,
      rotaId: state.rotaId,
      latitude: novaPosicao.latitude,
      longitude: novaPosicao.longitude,
      speed: speed,
      heading: heading,
      status: state.desvioDetectado ? 'desvio' : 'em_rota',
      ultimaAtualizacao: agora,
    );

    try {
      await _repository.atualizarPosicaoAtiva(telemetria);
    } catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(
            errorMessage: error is FirebaseException
                ? 'O envio foi negado. As posições salvas serão preservadas no aparelho.'
                : 'Não foi possível salvar a posição no aparelho. Verifique o armazenamento.',
          ),
        );
      }
      return;
    }

    final pendentes = await _repository.pingsOfflinePendentes;
    if (!isClosed && pendentes != state.pingsOfflinePendentes) {
      emit(state.copyWith(pingsOfflinePendentes: pendentes));
    }
  }

  /// Também roda com GPS pausado, para enviar pendências quando a rede voltar.
  Future<void> atualizarSincronizacao() async {
    if (_refreshingSync ||
        isClosed ||
        state.isPercursoTeste ||
        _operacaoSimulada) {
      return;
    }
    _refreshingSync = true;
    String? failure;
    try {
      final count = await _repository.pingsOfflinePendentes;
      if (isClosed) return;
      emit(state.copyWith(pingsOfflinePendentes: count, isSyncing: count > 0));
      if (count > 0) {
        await _repository.sincronizarPingsOffline().timeout(
          const Duration(seconds: 10),
        );
      }
    } on TimeoutException {
      // O SDK pode confirmar posteriormente; nenhuma pendência é apagada aqui.
    } on FirebaseException catch (error) {
      failure = ['permission-denied', 'unauthenticated'].contains(error.code)
          ? 'Envio bloqueado pela conta ou permissão. Posições preservadas.'
          : 'Aguardando conexão. Posições preservadas no aparelho.';
    } catch (_) {
      failure =
          'Não foi possível sincronizar. Posições preservadas no aparelho.';
    } finally {
      try {
        final count = await _repository.pingsOfflinePendentes;
        if (!isClosed) {
          emit(
            state.copyWith(
              pingsOfflinePendentes: count,
              isSyncing: false,
              syncErrorMessage: failure,
              clearSyncError: failure == null,
            ),
          );
        }
      } catch (_) {
        if (!isClosed) {
          emit(state.copyWith(isSyncing: false, syncErrorMessage: failure));
        }
      }
      _refreshingSync = false;
    }
    if (!isClosed &&
        !state.autorizacaoRevogada &&
        state.finalizacaoPendente &&
        !state.isFinalizando) {
      await finalizarRota(automatico: true);
    }
  }

  void _iniciarSincronizacaoPeriodica() {
    if (_gpsTeste || _rotaDemonstracao) return;
    _syncTimer?.cancel();
    _syncTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => unawaited(atualizarSincronizacao()),
    );
    unawaited(atualizarSincronizacao());
  }

  String? get _assignment => _rotaAgendada == null
      ? null
      : jsonEncode(_rotaAgendada!.toAssignmentMap());

  bool _mesmoDia(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Recupera antes de consultar GPS ou recalcular ruas. Nunca liga GPS sozinho.
  Future<bool> recuperarSessaoSalva() async {
    if (_sessionStore == null || _gpsTeste || _rotaDemonstracao) return false;
    final saved = await _sessionStore.load(state.rotaId);
    if (saved == null) return false;
    final data = saved.snapshot;
    _dailyReserved = data['dailyReserved'] == true;
    _legacyRecovered = !data.containsKey('dailyReserved');
    if (data['version'] != 1 ||
        data['assignment'] != _assignment ||
        data['email'] != state.motoristaEmail ||
        data['vehicle'] != state.veiculo) {
      _sessionRecoveryBlocked = true;
      throw StateError(
        'A rota foi alterada. A coleta salva foi preservada; solicite revisão antes de continuar.',
      );
    }
    if (_rotaAgendada?.recorrente == true &&
        data['completed'] == true &&
        !_mesmoDia(DateTime.parse(data['start'] as String), DateTime.now()) &&
        _sessionStore is RestartableTrackingSessionStore &&
        await _repository.pingsOfflinePendentes == 0) {
      await _sessionStore.prepareNext(state.rotaId);
      return false;
    }
    final route = (data['route'] as List)
        .map((v) => LatLng((v[0] as num).toDouble(), (v[1] as num).toDouble()))
        .toList();
    final completed = List<bool>.from(data['validated'] as List);
    if (route.isEmpty ||
        route.length != completed.length ||
        data['pointCount'] != saved.points.length) {
      throw const FormatException('Sessão salva inconsistente.');
    }
    _historicoPontos
      ..clear()
      ..addAll(saved.points);
    _trajetoGps
      ..clear()
      ..addAll(saved.points.map((v) => LatLng(v.latitude, v.longitude)));
    _finalHistory = data['finalization'] == null
        ? null
        : RouteHistoryModel.fromMap(
            Map<String, dynamic>.from(data['finalization'] as Map),
          );
    _finalRequestSaved = _finalHistory != null;
    final position = data['position'] as List?;
    emit(
      state.copyWith(
        status: data['completed'] == true
            ? TrackingStatus.completed
            : TrackingStatus.paused,
        rotaDetalhada: route,
        pontosConcluidos: completed,
        ultimoIndiceValidado: data['lastValidated'] as int,
        progresso: (data['progress'] as num).toDouble(),
        distanciaTotalMetros: (data['distance'] as num).toDouble(),
        pontosGpsRegistrados: saved.points.length,
        inicioRota: DateTime.parse(data['start'] as String),
        fimRota: data['end'] == null
            ? null
            : DateTime.parse(data['end'] as String),
        posicaoAtual: position == null
            ? null
            : LatLng(
                (position[0] as num).toDouble(),
                (position[1] as num).toDouble(),
              ),
        desvioDetectado: data['deviated'] as bool,
        speed: 0,
        heading: (data['heading'] as num).toDouble(),
        sessaoRecuperada: true,
        finalizacaoPendente: data['completed'] != true && _finalHistory != null,
        isPercursoTeste: false,
        isSimulando: false,
      ),
    );
    return true;
  }

  /// Captura imutável e gravações em ordem: snapshot e pontos na mesma transação.
  Future<bool> salvarSessaoAtual() {
    if (_sessionStore == null ||
        _operacaoSimulada ||
        _rotaDemonstracao ||
        _gpsTeste ||
        state.isPercursoTeste ||
        state.inicioRota == null) {
      return Future.value(true);
    }
    final current = state;
    final saved = TrackingSession(
      snapshot: {
        'version': 1,
        'dailyReserved': _dailyReserved,
        'assignment': _assignment,
        'email': current.motoristaEmail,
        'vehicle': current.veiculo,
        'route': current.rotaDetalhada
            .map((v) => [v.latitude, v.longitude])
            .toList(),
        'validated': List<bool>.of(current.pontosConcluidos),
        'lastValidated': current.ultimoIndiceValidado,
        'progress': current.progresso,
        'distance': current.distanciaTotalMetros,
        'pointCount': _historicoPontos.length,
        'start': current.inicioRota!.toIso8601String(),
        'end': current.fimRota?.toIso8601String(),
        'position': current.posicaoAtual == null
            ? null
            : [current.posicaoAtual!.latitude, current.posicaoAtual!.longitude],
        'heading': current.heading,
        'deviated': current.desvioDetectado,
        'completed': current.status == TrackingStatus.completed,
        'finalization': _finalHistory?.toMap(),
      },
      points: _historicoPontos,
    );
    var success = true;
    _sessionWrite = _sessionWrite
        .then((_) => _sessionStore.save(current.rotaId, saved))
        .catchError((Object error) {
          success = false;
          if (!isClosed) {
            emit(
              state.copyWith(
                errorMessage:
                    'Não foi possível salvar o progresso no aparelho. Pause a coleta e verifique o armazenamento.',
              ),
            );
          }
        });
    return _sessionWrite.then((_) => success);
  }

  Future<void> prepararNovaColeta() async {
    if (state.status != TrackingStatus.completed ||
        state.isFinalizando ||
        state.finalizacaoPendente) {
      return;
    }
    if (!(_rotaAgendada?.disponivelEm(DateTime.now()) ?? true)) {
      emit(
        state.copyWith(
          errorMessage: 'Esta rota não está disponível para coleta hoje.',
        ),
      );
      return;
    }
    final previous = state;
    emit(state.copyWith(isFinalizando: true));
    await collectionBridge?.stop();
    try {
      await _sessionWrite;
      if (!previous.isPercursoTeste) {
        final storage = _sessionStore;
        if (storage is! RestartableTrackingSessionStore) {
          throw StateError(
            'Não foi possível preservar a coleta anterior neste aparelho.',
          );
        }
        if (await _repository.pingsOfflinePendentes != 0) {
          throw StateError('Aguarde o envio das posições salvas.');
        }
        await storage.prepareNext(previous.rotaId);
      }
      _historicoPontos.clear();
      _trajetoGps.clear();
      _finalHistory = null;
      _dailyReserved = false;
      _legacyRecovered = false;
      _finalRequestSaved = false;
      _ultimoEnvioFirestore = null;
      _operacaoSimulada = false;
      _primeiroGps = true;
      _indiceSimulacao = 0;
      emit(
        TrackingState(
          bairro: previous.bairro,
          motorista: previous.motorista,
          motoristaEmail: previous.motoristaEmail,
          veiculo: previous.veiculo,
          turno: previous.turno,
          tempoEstimado: previous.tempoEstimado,
          rotaId: previous.rotaId,
          rotaDetalhada: previous.rotaDetalhada,
          pontosConcluidos: List.filled(previous.rotaDetalhada.length, false),
          posicaoAtual: previous.posicaoAtual,
          isPercursoTeste: _rotaDemonstracao || _gpsTeste,
          cameraFollowTick: previous.cameraFollowTick + 1,
        ),
      );
    } catch (_) {
      emit(
        previous.copyWith(
          isFinalizando: false,
          errorMessage:
              'Não foi possível preparar a próxima coleta. A coleta anterior foi preservada; verifique a conexão e o armazenamento.',
        ),
      );
    }
  }

  void centralizarNoVeiculo() {
    emit(state.copyWith(cameraFollowTick: state.cameraFollowTick + 1));
  }

  // ============================================================
  // FINALIZAR ROTA
  // ============================================================

  Future<void> finalizarRota({bool automatico = false}) async {
    if (state.autorizacaoRevogada ||
        state.iniciando ||
        state.isFinalizando ||
        state.status == TrackingStatus.completed ||
        state.inicioRota == null) {
      return;
    }
    if (executionCoordinator != null &&
        !state.isPercursoTeste &&
        !_dailyReserved &&
        !_legacyRecovered) {
      emit(
        state.copyWith(
          errorMessage:
              'O início ainda não foi confirmado. Reconecte e tente iniciar antes de encerrar a coleta.',
        ),
      );
      return;
    }

    emit(state.copyWith(isFinalizando: true));

    try {
      _simulationTimer?.cancel();
      await _positionSubscription?.cancel();
      _positionSubscription = null;
      await _locationService.stopService();
      await collectionBridge?.stop();

      await _envioPendente;
      final agora = DateTime.now();
      if (_operacaoSimulada || _rotaDemonstracao || _gpsTeste) {
        emit(
          state.copyWith(
            status: TrackingStatus.completed,
            isFinalizando: false,
            isSimulando: true,
            fimRota: agora,
          ),
        );
        return;
      }
      if (_sessionStore != null) await _sessionWrite;
      if (_finalHistory == null) {
        final bytes = List.generate(16, (_) => Random.secure().nextInt(256));
        final id = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
        final frozen = state.copyWith(fimRota: agora);
        _finalHistory = RouteHistoryModel(
          id: id,
          rotaId: state.rotaId,
          bairro: state.bairro,
          motorista: state.motorista,
          veiculo: state.veiculo,
          turno: state.turno,
          tempoEstimado: state.tempoEstimado,
          tempoReal: frozen.tempoReal,
          distanciaPercorrida: state.distanciaFormatada,
          trechosValidados:
              '${state.pontosValidadosCount}/${state.pontosConcluidos.length}',
          progresso: state.progresso,
          status: state.progresso >= 1 ? 'Concluída' : 'Parcialmente concluída',
          dataFinalizacao: agora,
        );
      }
      emit(state.copyWith(fimRota: _finalHistory!.dataFinalizacao));
      if (_sessionStore != null && !await salvarSessaoAtual()) {
        if (!_finalRequestSaved) {
          _finalHistory = null;
          emit(state.copyWith(finalizacaoPendente: false, limparFimRota: true));
        }
        throw StateError(
          'Não foi possível guardar o pedido de encerramento no aparelho. Verifique o armazenamento.',
        );
      }
      _finalRequestSaved = true;
      emit(state.copyWith(finalizacaoPendente: true));
      final pending = await _repository.pingsOfflinePendentes;
      if (pending > 0) {
        await _repository.sincronizarPingsOffline().timeout(
          const Duration(seconds: 12),
        );
        if (await _repository.pingsOfflinePendentes > 0) {
          throw TimeoutException('Posições aguardam confirmação.');
        }
      }
      await _repository
          .finalizarOperacao(
            FinalizationRequest(
              history: _finalHistory!,
              motoristaEmail: state.motoristaEmail,
              inicio: state.inicioRota!,
              points: _historicoPontos,
              execution: _dailyReserved ? _daily : null,
            ),
          )
          .timeout(const Duration(seconds: 20));
      await collectionBridge?.finish(
        '${state.rotaId}_${state.inicioRota!.millisecondsSinceEpoch}',
      );
      if (isClosed) return;
      emit(
        state.copyWith(
          status: TrackingStatus.completed,
          isFinalizando: false,
          finalizacaoPendente: false,
          clearSyncError: true,
        ),
      );
      if (_sessionStore != null && !await salvarSessaoAtual()) {
        // Servidor já confirmou. Reabertura poderá repetir o mesmo pedido, sem criar outro registro.
        emit(
          state.copyWith(
            status: TrackingStatus.paused,
            finalizacaoPendente: true,
            errorMessage:
                'Encerramento confirmado no servidor. Não foi possível guardar a confirmação no aparelho; tentaremos novamente.',
          ),
        );
      }
    } catch (e) {
      if (isClosed) return;
      emit(
        state.copyWith(
          isFinalizando: false,
          status: TrackingStatus.error,
          errorMessage: automatico ? null : _mensagemFinalizacao(e),
          syncErrorMessage: _mensagemFinalizacao(e),
        ),
      );
    }
  }

  // ============================================================
  // AUXILIARES
  // ============================================================

  String _mensagemFinalizacao(Object error) {
    if (error is StateError) return error.message.toString();
    if (error is FirebaseException &&
        ['permission-denied', 'unauthenticated'].contains(error.code)) {
      return 'Não há permissão para confirmar esta coleta. O pedido salvo foi preservado; entre na conta correta ou solicite revisão.';
    }
    if (error is TimeoutException ||
        error is FirebaseException &&
            ['unavailable', 'deadline-exceeded'].contains(error.code)) {
      return _finalRequestSaved
          ? 'Encerramento salvo. Reconecte à internet para confirmar a finalização.'
          : 'Não foi possível encerrar a coleta. Tente novamente.';
    }
    return 'Não foi possível confirmar o encerramento. Verifique a conexão e o armazenamento; o pedido já salvo será preservado.';
  }

  Future<Position> _determinarPosicao() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      final fallback = await Geolocator.getLastKnownPosition();
      if (fallback != null) return fallback;
      return _posicaoPadraoGaragem();
    }

    var permissao = await Geolocator.checkPermission();
    if (permissao == LocationPermission.denied) {
      permissao = await Geolocator.requestPermission();
    }

    if (permissao == LocationPermission.denied ||
        permissao == LocationPermission.deniedForever) {
      final fallback = await Geolocator.getLastKnownPosition();
      if (fallback != null) return fallback;
      return _posicaoPadraoGaragem();
    }

    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 5),
        ),
      );
    } catch (_) {
      // Emuladores ou recintos sem sinal GPS imediato (evita loading infinito)
      final ultimaPosicao = await Geolocator.getLastKnownPosition();
      if (ultimaPosicao != null) {
        return ultimaPosicao;
      }
      return _posicaoPadraoGaragem();
    }
  }

  Position _posicaoPadraoGaragem() {
    return Position(
      latitude: -1.4557549, // Belém do Pará
      longitude: -48.4901799, // Belém do Pará
      timestamp: DateTime.now(),
      accuracy: 5.0,
      altitude: 0.0,
      altitudeAccuracy: 0.0,
      heading: 0.0,
      headingAccuracy: 0.0,
      speed: 0.0,
      speedAccuracy: 0.0,
    );
  }

  @override
  Future<void> close() async {
    await _authorization?.cancel();
    _syncTimer?.cancel();
    _simulationTimer?.cancel();
    await _positionSubscription?.cancel();
    await _locationService.stopService();
    await collectionBridge?.dispose();
    if (_sessionStore != null) await _sessionWrite;
    await _pauseDaily();
    return super.close();
  }
}
