import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../../core/services/background_location_service.dart';
import '../../../../models/collection_route_model.dart';
import '../../../../models/route_history_model.dart';
import '../../../../services/road_route_service.dart';
import '../../../../services/route_history_service.dart';
import '../../domain/models/telemetry_point.dart';
import '../../domain/models/vehicle_telemetry.dart';
import '../../domain/repositories/i_tracking_repository.dart';
import '../../domain/services/geo_routing_service.dart';
import 'tracking_state.dart';

class TrackingCubit extends Cubit<TrackingState> {
  final ITrackingRepository _repository;
  final IBackgroundLocationService _locationService;
  final RouteHistoryService _historyService;
  final RoadRouteService _roadRouteService;
  final GeoRoutingService _geoRoutingService;

  StreamSubscription<Position>? _positionSubscription;
  Timer? _simulationTimer;
  DateTime? _ultimoEnvioFirestore;

  final List<TelemetryPoint> _historicoPontos = [];
  final List<LatLng> _trajetoGps = [];

  // Intervalo mínimo entre gravações no Firestore (Efeito Uber - 5 segundos)
  static const Duration _intervaloEnvioFirestore = Duration(seconds: 5);

  TrackingCubit({
    required ITrackingRepository repository,
    required IBackgroundLocationService locationService,
    RouteHistoryService? historyService,
    RoadRouteService? roadRouteService,
    GeoRoutingService? geoRoutingService,
  })  : _repository = repository,
        _locationService = locationService,
        _historyService = historyService ?? RouteHistoryService(),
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
    final bairro = rotaModel?.bairro ?? rotaInicial?['bairro'] ?? 'Centro';
    final tempo = rotaModel?.tempoEstimado ?? rotaInicial?['tempo'] ?? '2h30min';
    final motorista =
        rotaModel?.motorista ?? rotaInicial?['motorista'] ?? 'Motorista';
    final veiculo =
        rotaModel?.veiculo ?? rotaInicial?['veiculo'] ?? 'Caminhão';
    final turno = rotaModel?.turno ?? rotaInicial?['turno'] ?? 'Turno';
    final rotaId = rotaModel?.id ?? 'rota_local';

    emit(state.copyWith(
      status: TrackingStatus.loading,
      bairro: bairro,
      tempoEstimado: tempo,
      motorista: motorista,
      veiculo: veiculo,
      turno: turno,
      rotaId: rotaId,
    ));

    try {
      final position = await _determinarPosicao();
      final localAtual = LatLng(position.latitude, position.longitude);

      List<LatLng> rota;

      if (rotaModel?.possuiPontosFixos == true) {
        final pontosFixos = rotaModel!.pontos;
        rota = pontosFixos
            .map((p) => LatLng(p.latitude, p.longitude))
            .toList();

        if (pontosFixos.length >= 2) {
          emit(state.copyWith(calculandoRotaReal: true));
          try {
            final rotaReal =
                await _roadRouteService.calcularRotaPelasRuas(pontosFixos);
            if (rotaReal.length >= 2) {
              rota = rotaReal;
            }
          } catch (e) {
            debugPrint('Erro ao calcular rota pelas ruas (usando fallback): $e');
          } finally {
            emit(state.copyWith(calculandoRotaReal: false));
          }
        }
      } else {
        rota = _geoRoutingService.gerarRotaTestePorBairro(localAtual, bairro);
      }

      final rotaDetalhada = _geoRoutingService.detalharRota(rota);
      final posicaoInicial =
          rotaDetalhada.isNotEmpty ? rotaDetalhada.first : localAtual;
      final pontosConcluidos = List.filled(rotaDetalhada.length, false);

      final validacao = _geoRoutingService.validarPontoNaRota(
        pontoAtual: posicaoInicial,
        rotaDetalhada: rotaDetalhada,
        pontosConcluidosAtuais: pontosConcluidos,
        ultimoIndiceValidado: -1,
      );

      _trajetoGps.clear();
      _trajetoGps.add(posicaoInicial);

      emit(state.copyWith(
        status: TrackingStatus.initial,
        posicaoAtual: posicaoInicial,
        rotaDetalhada: rotaDetalhada,
        pontosConcluidos: validacao.pontosConcluidos,
        ultimoIndiceValidado: validacao.ultimoIndiceValidado,
        progresso: validacao.progresso,
        desvioDetectado: validacao.foraDaRota,
        cameraFollowTick: state.cameraFollowTick + 1,
      ));
    } catch (e) {
      emit(state.copyWith(
        status: TrackingStatus.error,
        errorMessage: e.toString(),
        calculandoRotaReal: false,
      ));
    }
  }

  // ============================================================
  // RASTREAMENTO GPS EM TEMPO REAL
  // ============================================================

  void alternarRastreamento() {
    if (state.status == TrackingStatus.tracking && !state.isSimulando) {
      pausarRastreamento();
    } else {
      iniciarRastreamento();
    }
  }

  Future<void> iniciarRastreamento() async {
    _simulationTimer?.cancel();
    await _positionSubscription?.cancel();

    final inicio = state.inicioRota ?? DateTime.now();

    try {
      await _locationService.startService();

      _positionSubscription = _locationService.positionStream.listen(
        _processarNovaPosicaoGps,
        onError: (e) {
          emit(state.copyWith(
            status: TrackingStatus.error,
            errorMessage: 'Erro no sinal de GPS: $e',
          ));
        },
      );

      emit(state.copyWith(
        status: TrackingStatus.tracking,
        isSimulando: false,
        inicioRota: inicio,
        fimRota: null,
      ));
    } catch (e) {
      emit(state.copyWith(
        status: TrackingStatus.error,
        errorMessage: 'Falha ao iniciar GPS: $e',
      ));
    }
  }

  Future<void> pausarRastreamento() async {
    await _positionSubscription?.cancel();
    _positionSubscription = null;
    await _locationService.stopService();

    emit(state.copyWith(status: TrackingStatus.paused));
  }

  void _processarNovaPosicaoGps(Position pos) {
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
      animarCamera: true,
    );
  }

  // ============================================================
  // SIMULAÇÃO DO PERCURSO
  // ============================================================

  void simularPercurso() {
    if (state.rotaDetalhada.isEmpty) return;

    _positionSubscription?.cancel();
    _simulationTimer?.cancel();

    final posicaoInicial = state.rotaDetalhada.first;
    _trajetoGps.clear();
    _trajetoGps.add(posicaoInicial);

    emit(state.copyWith(
      status: TrackingStatus.tracking,
      isSimulando: true,
      inicioRota: DateTime.now(),
      fimRota: null,
      distanciaTotalMetros: 0.0,
      pontosGpsRegistrados: 0,
      pontosConcluidos: List.filled(state.rotaDetalhada.length, false),
      ultimoIndiceValidado: -1,
      progresso: 0.0,
      desvioDetectado: false,
      posicaoAtual: posicaoInicial,
      cameraFollowTick: state.cameraFollowTick + 1,
    ));

    var indice = 0;

    _simulationTimer = Timer.periodic(
      const Duration(milliseconds: 500),
      (timer) {
        if (indice >= state.rotaDetalhada.length) {
          final todosConcluidos =
              List.filled(state.rotaDetalhada.length, true);

          emit(state.copyWith(
            pontosConcluidos: todosConcluidos,
            ultimoIndiceValidado: state.rotaDetalhada.length - 1,
            progresso: 1.0,
            desvioDetectado: false,
            fimRota: DateTime.now(),
            status: TrackingStatus.tracking,
            isSimulando: false,
          ));

          _atualizarTelemetria(
            novaPosicao: state.rotaDetalhada.last,
            animarCamera: true,
          );

          timer.cancel();
          return;
        }

        final ponto = state.rotaDetalhada[indice];
        final animar = indice % 6 == 0;

        _atualizarTelemetria(
          novaPosicao: ponto,
          animarCamera: animar,
        );

        indice++;
      },
    );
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
  }) {
    final posicaoAnterior = state.posicaoAtual;
    double distanciaAcumulada = state.distanciaTotalMetros;

    if (posicaoAnterior != null) {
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
      timestamp: DateTime.now(),
    );
    _historicoPontos.add(telemetryPoint);

    emit(state.copyWith(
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
      cameraFollowTick:
          animarCamera ? state.cameraFollowTick + 1 : state.cameraFollowTick,
    ));

    _enviarTelemetriaAoFirestore(
      novaPosicao: novaPosicao,
      speed: speed,
      heading: heading,
    );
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
      motoristaEmail: state.motorista,
      rotaId: state.rotaId,
      latitude: novaPosicao.latitude,
      longitude: novaPosicao.longitude,
      speed: speed,
      heading: heading,
      status: state.desvioDetectado ? 'desvio' : 'em_rota',
      ultimaAtualizacao: agora,
    );

    await _repository.atualizarPosicaoAtiva(telemetria);

    final pendentes = await _repository.pingsOfflinePendentes;
    if (pendentes != state.pingsOfflinePendentes) {
      emit(state.copyWith(pingsOfflinePendentes: pendentes));
    }
  }

  void centralizarNoVeiculo() {
    emit(state.copyWith(cameraFollowTick: state.cameraFollowTick + 1));
  }

  // ============================================================
  // FINALIZAR ROTA
  // ============================================================

  Future<void> finalizarRota() async {
    if (state.isFinalizando) return;

    emit(state.copyWith(isFinalizando: true));

    try {
      _simulationTimer?.cancel();
      await _positionSubscription?.cancel();
      _positionSubscription = null;
      await _locationService.stopService();

      final agora = DateTime.now();
      final validados = state.pontosValidadosCount;
      final totalPontos = state.pontosConcluidos.length;

      final historico = RouteHistoryModel(
        id: agora.millisecondsSinceEpoch.toString(),
        rotaId: state.rotaId,
        bairro: state.bairro,
        motorista: state.motorista,
        veiculo: state.veiculo,
        turno: state.turno,
        tempoEstimado: state.tempoEstimado,
        tempoReal: state.tempoReal,
        distanciaPercorrida: state.distanciaFormatada,
        trechosValidados: '$validados/$totalPontos',
        progresso: state.progresso,
        status: state.progresso >= 1.0 ? 'Concluída' : 'Parcialmente concluída',
        dataFinalizacao: agora,
      );

      // Salva histórico no Firestore do usuário
      await _historyService.salvarHistorico(historico);

      // Remove veículo dos veículos ativos no painel do supervisor
      await _repository.removerVeiculoAtivo(state.veiculo);

      // Salva histórico consolidado da telemetria
      await _repository.salvarHistoricoOperacao(
        rotaId: state.rotaId,
        motoristaEmail: state.motorista,
        veiculoId: state.veiculo,
        pontos: List.unmodifiable(_historicoPontos),
        inicio: state.inicioRota ?? agora,
        fim: agora,
      );

      // Sincroniza qualquer ping retido
      await _repository.sincronizarPingsOffline();

      emit(state.copyWith(
        status: TrackingStatus.completed,
        isFinalizando: false,
        fimRota: agora,
      ));
    } catch (e) {
      emit(state.copyWith(
        isFinalizando: false,
        status: TrackingStatus.error,
        errorMessage: 'Não foi possível finalizar a rota: $e',
      ));
    }
  }

  // ============================================================
  // AUXILIARES
  // ============================================================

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
    _simulationTimer?.cancel();
    await _positionSubscription?.cancel();
    await _locationService.stopService();
    return super.close();
  }
}
