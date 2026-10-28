import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../../models/route_history_model.dart';
import 'telemetry_point.dart';
import 'daily_execution.dart';

class FinalizationRequest {
  final RouteHistoryModel history;
  final String motoristaEmail;
  final DateTime inicio;
  final List<TelemetryPoint> points;
  final DailyExecution? execution;
  FinalizationRequest({
    required this.history,
    required this.motoristaEmail,
    required this.inicio,
    required List<TelemetryPoint> points,
    this.execution,
  }) : points = List.unmodifiable(points);
  Map<String, dynamic> get personalData => {
    ...history.toMap(),
    'dataFinalizacao': Timestamp.fromDate(history.dataFinalizacao),
  };
  Map<String, dynamic> get operationalData => {
    'rotaId': history.rotaId,
    'motoristaEmail': motoristaEmail,
    'veiculoId': history.veiculo,
    'inicio': inicio.toIso8601String(),
    'fim': history.dataFinalizacao.toIso8601String(),
    'totalPontos': points.length,
    'pontos': points.map((p) => p.toMap()).toList(),
  };
}

/// Comparação por conteúdo, independente da ordem de campos retornada pelo SDK.
String canonicalFinalization(Object? value) {
  Object? normalize(Object? v) {
    if (v is Timestamp) return v.toDate().toUtc().toIso8601String();
    if (v is Map) {
      final keys = v.keys.map((k) => k.toString()).toList()..sort();
      return {for (final k in keys) k: normalize(v[k])};
    }
    if (v is List) return v.map(normalize).toList();
    if (v is num) return v.toDouble();
    return v;
  }

  return jsonEncode(normalize(value));
}
