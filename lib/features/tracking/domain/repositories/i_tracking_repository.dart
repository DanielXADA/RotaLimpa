import '../../../../core/services/offline_sync_queue.dart';
import '../models/telemetry_point.dart';
import '../models/vehicle_telemetry.dart';
import '../models/finalization_request.dart';

/// Contrato para persistência e transmissão de telemetria de coleta.
abstract class ITrackingRepository {
  /// Confirma ambos os históricos e a retirada do veículo numa transação.
  Future<void> finalizarOperacao(FinalizationRequest request);

  /// Atualiza o documento único do veículo na coleção `veiculos_ativos`.
  Future<void> atualizarPosicaoAtiva(VehicleTelemetry telemetria);

  /// Remove o veículo da lista de veículos ativos ao finalizar a operação.
  Future<void> removerVeiculoAtivo(String veiculoId);

  /// Salva o histórico final consolidado com todos os pontos ou polyline compactada.
  Future<void> salvarHistoricoOperacao({
    required String rotaId,
    required String motoristaEmail,
    required String veiculoId,
    required List<TelemetryPoint> pontos,
    required DateTime inicio,
    required DateTime fim,
  });

  /// Enfileira um ping localmente quando não houver sinal de internet.
  Future<void> enfileirarPingOffline(OfflinePing ping);

  /// Sincroniza em lote os pings pendentes com o Firestore.
  Future<int> sincronizarPingsOffline();

  /// Quantidade atual de pings aguardando sincronização.
  Future<int> get pingsOfflinePendentes;
}
