import 'package:equatable/equatable.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

enum TrackingStatus {
  initial,
  loading,
  tracking,
  paused,
  deviated,
  completed,
  error,
}

class TrackingState extends Equatable {
  final TrackingStatus status;
  final LatLng? posicaoAtual;
  final LatLng? posicaoAnterior;
  final double speed;
  final double heading;
  final double distanciaTotalMetros;
  final bool desvioDetectado;
  final int pingsOfflinePendentes;
  final String? errorMessage;

  // Dados da Rota e Telemetria
  final List<LatLng> rotaDetalhada;
  final List<bool> pontosConcluidos;
  final int ultimoIndiceValidado;
  final double progresso;
  final bool calculandoRotaReal;
  final bool isSimulando;
  final bool isFinalizando;
  final int pontosGpsRegistrados;
  final DateTime? inicioRota;
  final DateTime? fimRota;

  // Metadados da Operação
  final String bairro;
  final String motorista;
  final String veiculo;
  final String turno;
  final String tempoEstimado;
  final String rotaId;

  // Gatilho para animação da câmera do mapa
  final int cameraFollowTick;

  const TrackingState({
    this.status = TrackingStatus.initial,
    this.posicaoAtual,
    this.posicaoAnterior,
    this.speed = 0.0,
    this.heading = 0.0,
    this.distanciaTotalMetros = 0.0,
    this.desvioDetectado = false,
    this.pingsOfflinePendentes = 0,
    this.errorMessage,
    this.rotaDetalhada = const [],
    this.pontosConcluidos = const [],
    this.ultimoIndiceValidado = -1,
    this.progresso = 0.0,
    this.calculandoRotaReal = false,
    this.isSimulando = false,
    this.isFinalizando = false,
    this.pontosGpsRegistrados = 0,
    this.inicioRota,
    this.fimRota,
    this.bairro = 'Centro',
    this.motorista = 'Motorista',
    this.veiculo = 'Caminhão',
    this.turno = 'Turno',
    this.tempoEstimado = '2h30min',
    this.rotaId = 'rota_local',
    this.cameraFollowTick = 0,
  });

  int get percentualProgresso => (progresso * 100).round();

  int get pontosValidadosCount =>
      pontosConcluidos.where((concluido) => concluido).length;

  List<LatLng> get rotaValidada {
    if (ultimoIndiceValidado < 1) {
      return const [];
    }
    return rotaDetalhada.take(ultimoIndiceValidado + 1).toList();
  }

  String get tempoReal {
    if (inicioRota == null) {
      return 'Não iniciado';
    }

    final duracao = (fimRota ?? DateTime.now()).difference(inicioRota!);
    final horas = duracao.inHours;
    final minutos = duracao.inMinutes.remainder(60);

    return horas > 0 ? '${horas}h ${minutos}min' : '${duracao.inMinutes}min';
  }

  String get distanciaFormatada {
    return distanciaTotalMetros >= 1000
        ? '${(distanciaTotalMetros / 1000).toStringAsFixed(2)} km'
        : '${distanciaTotalMetros.toStringAsFixed(0)} m';
  }

  TrackingState copyWith({
    TrackingStatus? status,
    LatLng? posicaoAtual,
    LatLng? posicaoAnterior,
    double? speed,
    double? heading,
    double? distanciaTotalMetros,
    bool? desvioDetectado,
    int? pingsOfflinePendentes,
    String? errorMessage,
    List<LatLng>? rotaDetalhada,
    List<bool>? pontosConcluidos,
    int? ultimoIndiceValidado,
    double? progresso,
    bool? calculandoRotaReal,
    bool? isSimulando,
    bool? isFinalizando,
    int? pontosGpsRegistrados,
    DateTime? inicioRota,
    DateTime? fimRota,
    String? bairro,
    String? motorista,
    String? veiculo,
    String? turno,
    String? tempoEstimado,
    String? rotaId,
    int? cameraFollowTick,
  }) {
    return TrackingState(
      status: status ?? this.status,
      posicaoAtual: posicaoAtual ?? this.posicaoAtual,
      posicaoAnterior: posicaoAnterior ?? this.posicaoAnterior,
      speed: speed ?? this.speed,
      heading: heading ?? this.heading,
      distanciaTotalMetros: distanciaTotalMetros ?? this.distanciaTotalMetros,
      desvioDetectado: desvioDetectado ?? this.desvioDetectado,
      pingsOfflinePendentes:
          pingsOfflinePendentes ?? this.pingsOfflinePendentes,
      errorMessage: errorMessage,
      rotaDetalhada: rotaDetalhada ?? this.rotaDetalhada,
      pontosConcluidos: pontosConcluidos ?? this.pontosConcluidos,
      ultimoIndiceValidado:
          ultimoIndiceValidado ?? this.ultimoIndiceValidado,
      progresso: progresso ?? this.progresso,
      calculandoRotaReal: calculandoRotaReal ?? this.calculandoRotaReal,
      isSimulando: isSimulando ?? this.isSimulando,
      isFinalizando: isFinalizando ?? this.isFinalizando,
      pontosGpsRegistrados:
          pontosGpsRegistrados ?? this.pontosGpsRegistrados,
      inicioRota: inicioRota ?? this.inicioRota,
      fimRota: fimRota ?? this.fimRota,
      bairro: bairro ?? this.bairro,
      motorista: motorista ?? this.motorista,
      veiculo: veiculo ?? this.veiculo,
      turno: turno ?? this.turno,
      tempoEstimado: tempoEstimado ?? this.tempoEstimado,
      rotaId: rotaId ?? this.rotaId,
      cameraFollowTick: cameraFollowTick ?? this.cameraFollowTick,
    );
  }

  @override
  List<Object?> get props => [
        status,
        posicaoAtual,
        posicaoAnterior,
        speed,
        heading,
        distanciaTotalMetros,
        desvioDetectado,
        pingsOfflinePendentes,
        errorMessage,
        rotaDetalhada,
        pontosConcluidos,
        ultimoIndiceValidado,
        progresso,
        calculandoRotaReal,
        isSimulando,
        isFinalizando,
        pontosGpsRegistrados,
        inicioRota,
        fimRota,
        bairro,
        motorista,
        veiculo,
        turno,
        tempoEstimado,
        rotaId,
        cameraFollowTick,
      ];
}
