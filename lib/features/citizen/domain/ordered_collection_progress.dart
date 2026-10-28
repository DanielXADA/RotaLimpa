import '../../tracking/domain/models/telemetry_point.dart';
import 'collection_approach.dart';
import 'collection_street_matcher.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Avanço monotônico pela sequência aprovada. Nunca retorna a uma passagem concluída.
class OrderedCollectionProgress {
  int _index = 0;
  String? _session;
  TelemetryPoint? _previous;
  void reset() {
    _index = 0;
    _session = null;
    _previous = null;
  }

  MatchedCollectionPosition? accept(
    CollectionStreetMatcher matcher,
    TelemetryPoint point,
    DateTime now,
    String session,
  ) {
    if (_session != session) {
      reset();
      _session = session;
    }
    if (session.isEmpty || matcher.passes.isEmpty) return null;
    final previous = _previous;
    if (previous != null && !point.timestamp.isAfter(previous.timestamp)) {
      return null;
    }
    final active = matcher.passes[_index];
    var match = matcher.match(point, now, activePassId: active.id);
    // Ao restaurar uma coleta após o aplicativo ser fechado, o mapa principal
    // recupera o progresso salvo, mas este filtro não possui estado persistido.
    // Reancora uma única vez em uma passagem inequívoca e, a partir daí,
    // conserva o avanço monotônico normal.
    if (previous == null && match == null) {
      final candidates = <(int, MatchedCollectionPosition)>[];
      for (var index = _index + 1; index < matcher.passes.length; index++) {
        final candidate = matcher.match(
          point,
          now,
          activePassId: matcher.passes[index].id,
        );
        if (candidate != null) candidates.add((index, candidate));
      }
      if (candidates.length == 1) {
        _index = candidates.single.$1;
        match = candidates.single.$2;
      }
    }
    if (previous != null && _index + 1 < matcher.passes.length) {
      final old = CollectionApproachEvaluator.projectPosition(
        LatLng(previous.latitude, previous.longitude),
        active.geometry,
      );
      final end = CollectionApproachEvaluator.projectPosition(
        active.geometry.last,
        active.geometry,
      ).along;
      // Uma transição exige estar no fim anterior, leitura recente e entrada na próxima passagem.
      if (end - old.along <= 20 &&
          point.timestamp.difference(previous.timestamp) <=
              const Duration(seconds: 20)) {
        final next = matcher.passes[_index + 1];
        final candidate = matcher.match(point, now, activePassId: next.id);
        if (candidate != null) {
          final projection = CollectionApproachEvaluator.projectPosition(
            candidate.position,
            next.geometry,
          );
          final oldNext = CollectionApproachEvaluator.projectPosition(
            LatLng(previous.latitude, previous.longitude),
            next.geometry,
          );
          if (projection.along - oldNext.along >
              point.accuracy + previous.accuracy) {
            _index++;
            match = candidate;
          }
        }
      }
    }
    if (match != null) {
      if (previous != null &&
          point.timestamp.difference(previous.timestamp) <=
              const Duration(seconds: 20)) {
        final geometry = matcher.passes[_index].geometry;
        final a = CollectionApproachEvaluator.projectPosition(
          LatLng(previous.latitude, previous.longitude),
          geometry,
        );
        final b = CollectionApproachEvaluator.projectPosition(
          match.position,
          geometry,
        );
        if (b.along + point.accuracy + previous.accuracy < a.along) return null;
      }
      _previous = point;
    }
    return match;
  }
}
