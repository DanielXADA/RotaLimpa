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
  final bool isSyncing;
  final String? syncErrorMessage;
  final String? errorMessage;

  // Dados da Rota e Telemetria
  final List<LatLng> rotaDetalhada;
  final List<bool> pontosConcluidos;
  final int ultimoIndiceValidado;
  final double progresso;
  final bool calculandoRotaReal;
  final bool isSimulando;
  final bool isPercursoTeste;
  final bool isFinalizando;
  final bool sessaoRecuperada;
  final bool finalizacaoPendente;
  final bool autorizacaoRevogada;
  final bool iniciando;
  final int pontosGpsRegistrados;
  final DateTime? inicioRota;
  final DateTime? fimRota;

  // Metadados da Operação
  final String bairro;
  final String motorista;
  final String motoristaEmail;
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
    this.isSyncing = false,
    this.syncErrorMessage,
    this.errorMessage,
    this.rotaDetalhada = const [],
    this.pontosConcluidos = const [],
    this.ultimoIndiceValidado = -1,
    this.progresso = 0.0,
    this.calculandoRotaReal = false,
    this.isSimulando = false,
    this.isPercursoTeste = false,
    this.isFinalizando = false,
    this.sessaoRecuperada = false,
    this.finalizacaoPendente = false,
    this.autorizacaoRevogada = false,
    this.iniciando = false,
    this.pontosGpsRegistrados = 0,
    this.inicioRota,
    this.fimRota,
    this.bairro = 'Centro',
    this.motorista = 'Motorista',
    this.motoristaEmail = '',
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
    bool? isSyncing,
    String? syncErrorMessage,
    bool clearSyncError = false,
    String? errorMessage,
    List<LatLng>? rotaDetalhada,
    List<bool>? pontosConcluidos,
    int? ultimoIndiceValidado,
    double? progresso,
    bool? calculandoRotaReal,
    bool? isSimulando,
    bool? isPercursoTeste,
    bool limparFimRota = false,
    bool? isFinalizando,
    bool? sessaoRecuperada,
    bool? finalizacaoPendente,
    bool? autorizacaoRevogada,
    bool? iniciando,
    int? pontosGpsRegistrados,
    DateTime? inicioRota,
    DateTime? fimRota,
    String? bairro,
    String? motorista,
    String? motoristaEmail,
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
      isSyncing: isSyncing ?? this.isSyncing,
      syncErrorMessage: clearSyncError
          ? null
          : syncErrorMessage ?? this.syncErrorMessage,
      errorMessage: errorMessage,
      rotaDetalhada: rotaDetalhada ?? this.rotaDetalhada,
      pontosConcluidos: pontosConcluidos ?? this.pontosConcluidos,
      ultimoIndiceValidado: ultimoIndiceValidado ?? this.ultimoIndiceValidado,
      progresso: progresso ?? this.progresso,
      calculandoRotaReal: calculandoRotaReal ?? this.calculandoRotaReal,
      isSimulando: isSimulando ?? this.isSimulando,
      isPercursoTeste: isPercursoTeste ?? this.isPercursoTeste,
      isFinalizando: isFinalizando ?? this.isFinalizando,
      sessaoRecuperada: sessaoRecuperada ?? this.sessaoRecuperada,
      finalizacaoPendente: finalizacaoPendente ?? this.finalizacaoPendente,
      autorizacaoRevogada: autorizacaoRevogada ?? this.autorizacaoRevogada,
      iniciando: iniciando ?? this.iniciando,
      pontosGpsRegistrados: pontosGpsRegistrados ?? this.pontosGpsRegistrados,
      inicioRota: inicioRota ?? this.inicioRota,
      fimRota: limparFimRota ? null : fimRota ?? this.fimRota,
      bairro: bairro ?? this.bairro,
      motorista: motorista ?? this.motorista,
      motoristaEmail: motoristaEmail ?? this.motoristaEmail,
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
    isSyncing,
    syncErrorMessage,
    errorMessage,
    rotaDetalhada,
    pontosConcluidos,
    ultimoIndiceValidado,
    progresso,
    calculandoRotaReal,
    isSimulando,
    isPercursoTeste,
    isFinalizando,
    sessaoRecuperada,
    finalizacaoPendente,
    autorizacaoRevogada,
    iniciando,
    pontosGpsRegistrados,
    inicioRota,
    fimRota,
    bairro,
    motorista,
    motoristaEmail,
    veiculo,
    turno,
    tempoEstimado,
    rotaId,
    cameraFollowTick,
  ];
}
