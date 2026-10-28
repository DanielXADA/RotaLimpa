import 'dart:async';

/// Representação de um ping de GPS retido na fila local quando offline.
class OfflinePing {
  final String id;
  final String rotaId;
  final String veiculoId;
  final double latitude;
  final double longitude;
  final double speed;
  final double heading;
  final DateTime timestamp;

  const OfflinePing({
    required this.id,
    required this.rotaId,
    required this.veiculoId,
    required this.latitude,
    required this.longitude,
    required this.speed,
    required this.heading,
    required this.timestamp,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'rotaId': rotaId,
      'veiculoId': veiculoId,
      'latitude': latitude,
      'longitude': longitude,
      'speed': speed,
      'heading': heading,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  factory OfflinePing.fromMap(Map<String, dynamic> map) {
    return OfflinePing(
      id: map['id'] as String,
      rotaId: map['rotaId'] as String,
      veiculoId: map['veiculoId'] as String,
      latitude: (map['latitude'] as num).toDouble(),
      longitude: (map['longitude'] as num).toDouble(),
      speed: (map['speed'] as num).toDouble(),
      heading: (map['heading'] as num).toDouble(),
      timestamp: DateTime.parse(map['timestamp'] as String),
    );
  }
}

/// Contrato para a fila de sincronização offline.
/// Permite reter pings localmente quando não há sinal de rede e descarregar em lote
/// no Firestore assim que o sinal 3G/4G restabelecer.
abstract class IOfflineSyncQueue {
  /// Adiciona um novo ping à fila offline.
  Future<void> enqueue(OfflinePing ping);

  /// Recupera todos os pings pendentes.
  Future<List<OfflinePing>> getPendingPings({int? limit});

  /// Remove da fila os pings sincronizados com sucesso.
  Future<void> removePings(List<String> pingIds);

  /// Quantidade de pings aguardando sincronização.
  Future<int> get pendingCount;

  /// Limpa a fila inteira após confirmação da rota.
  Future<void> clearQueue();
}

/// Implementação em memória inicial da fila offline.
/// Na Sprint de persistência local, poderá ser plugada ao SQLite ou Hive.
class InMemoryOfflineSyncQueue implements IOfflineSyncQueue {
  final List<OfflinePing> _queue = [];

  @override
  Future<void> enqueue(OfflinePing ping) async {
    _queue.add(ping);
  }

  @override
  Future<List<OfflinePing>> getPendingPings({int? limit}) async {
    return List.unmodifiable(limit == null ? _queue : _queue.take(limit));
  }

  @override
  Future<void> removePings(List<String> pingIds) async {
    final idsSet = pingIds.toSet();
    _queue.removeWhere((item) => idsSet.contains(item.id));
  }

  @override
  Future<int> get pendingCount async => _queue.length;

  @override
  Future<void> clearQueue() async {
    _queue.clear();
  }
}
