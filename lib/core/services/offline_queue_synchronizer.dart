import 'offline_sync_queue.dart';

/// Mantém uma única drenagem e confirma cada lote antes de apagar localmente.
class OfflineQueueSynchronizer {
  final IOfflineSyncQueue queue;
  final Future<void> Function(List<OfflinePing>) sendBatch;
  final bool Function() canSynchronize;
  final int batchSize;
  Future<int>? _running;

  OfflineQueueSynchronizer({
    required this.queue,
    required this.sendBatch,
    required this.canSynchronize,
    this.batchSize = 10,
  }) {
    if (batchSize < 1 || batchSize > 10) throw ArgumentError('Lote inválido.');
  }

  Future<int> synchronize() =>
      _running ??= _drain().whenComplete(() => _running = null);

  Future<int> _drain() async {
    var confirmed = 0;
    while (canSynchronize()) {
      final pending = await queue.getPendingPings(limit: batchSize);
      if (pending.isEmpty) return confirmed;
      final batch = pending.take(batchSize).toList();
      if (!canSynchronize()) return confirmed;
      await sendBatch(batch);
      // Uma troca de conta não confirma a fila usando a identidade seguinte.
      if (!canSynchronize()) return confirmed;
      await queue.removePings(batch.map((p) => p.id).toList());
      confirmed += batch.length;
    }
    return confirmed;
  }
}
