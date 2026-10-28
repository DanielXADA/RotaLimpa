import '../data/public_collection_sample.dart';
import 'collection_approach.dart';

/// Mantém duas amostras válidas sem reaproveitar avanço de outra sessão.
/// O chamador deve reavaliar também quando o GPS do cidadão ou o relógio mudar.
class CitizenApproachSession {
  PublicCollectionSample? _current, _previous;
  final _gate = CollectionAlertGate();
  void accept(PublicCollectionSample? update, DateTime now) {
    if (update == null || !update.availableAt(now)) {
      disconnect();
      return;
    }
    final old = _current;
    if (old != null &&
        old.sample.sessionId == update.sample.sessionId &&
        old.sample.location.revision == update.sample.location.revision &&
        old.sample.location.passId == update.sample.location.passId &&
        old.sample.location.streetId == update.sample.location.streetId) {
      // Repetição de snapshot não substitui a amostra anterior; regressão é ignorada.
      if (!update.sample.location.observedAt.isAfter(
        old.sample.location.observedAt,
      )) {
        return;
      }
      final anchor = _previous;
      final gap = anchor == null
          ? const Duration(seconds: 21)
          : update.sample.location.observedAt.difference(
              anchor.sample.location.observedAt,
            );
      if (anchor == null || gap > const Duration(seconds: 20)) {
        _previous = old;
      }
    } else {
      _previous = null;
    }
    _current = update;
  }

  CollectionApproach evaluate({
    required CollectionStreetPass pass,
    required MatchedCollectionPosition citizen,
    required DateTime now,
  }) {
    final current = _current;
    if (current == null || !current.availableAt(now)) {
      return const CollectionApproach(ApproachStatus.unavailable);
    }
    return const CollectionApproachEvaluator().evaluate(
      pass: pass,
      citizen: citizen,
      current: current.sample,
      previous: _previous?.sample,
      now: now,
    );
  }

  bool takeAlert({
    required CollectionStreetPass pass,
    required MatchedCollectionPosition citizen,
    required DateTime now,
  }) {
    final result = evaluate(pass: pass, citizen: citizen, now: now);
    return _gate.take(
      result,
      sessionId: _current?.sample.sessionId ?? '',
      pass: pass,
    );
  }

  void disconnect() {
    _current = null;
    _previous = null;
  }

  /// Troca de conta exige uma instância nova; reset limpa também duplicados.
  void reset() {
    disconnect();
    _gate.clear();
  }
}
