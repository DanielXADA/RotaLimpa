import 'collection_approach.dart';

enum CollectionJourneyStage { waiting, started, approaching, imminent, passed }

/// Deduplica por sessão/revisão. Passagem exige duas amostras distintas.
class CollectionJourney {
  String? _key;
  final _stages = <String, CollectionJourneyStage>{};
  final _passCandidates = <String, DateTime>{};
  CollectionJourneyStage get stage =>
      _stages[_key] ?? CollectionJourneyStage.waiting;

  /// Switch the visible occurrence before its first GPS sample arrives.
  void select(String key) => _key = key;
  CollectionJourneyStage? update(
    CollectionApproach result, {
    required String key,
    required DateTime observedAt,
  }) {
    _key = key;
    if (key.isEmpty || stage == CollectionJourneyStage.passed) return null;
    if (_stages.length > 32 && !_stages.containsKey(key)) {
      final oldest = _stages.keys.first;
      _stages.remove(oldest);
      _passCandidates.remove(oldest);
    }
    if (result.status == ApproachStatus.alreadyPassed) {
      // Margem maior que a incerteza combinada do GPS; não basta tocar no ponto.
      if (result.distanceAlongStreet == null ||
          result.distanceAlongStreet! > -30) {
        _passCandidates.remove(key);
        return null;
      }
      final candidate = _passCandidates[key];
      if (candidate == null) {
        _passCandidates[key] = observedAt;
        return null;
      }
      if (!observedAt.isAfter(candidate)) return null;
      if (observedAt.difference(candidate) > const Duration(seconds: 20)) {
        _passCandidates[key] = observedAt;
        return null;
      }
      _stages[key] = CollectionJourneyStage.passed;
      return CollectionJourneyStage.passed;
    }
    _passCandidates.remove(key);
    CollectionJourneyStage next;
    if (result.status == ApproachStatus.tooFar) {
      next = CollectionJourneyStage.started;
    } else if (result.eligible && result.distanceAlongStreet != null) {
      next = result.distanceAlongStreet! <= 80
          ? CollectionJourneyStage.imminent
          : CollectionJourneyStage.approaching;
    } else {
      return null;
    }
    if (next.index <= stage.index) return null;
    _stages[key] = next;
    return next;
  }
}
