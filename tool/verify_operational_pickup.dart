// Manual, read-only preflight. Input is exported from the authorized project;
// output deliberately omits coordinates and account credentials.
import 'dart:convert';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:coleta_gps/features/citizen/data/operational_collection_link.dart';
import 'package:coleta_gps/features/tracking/domain/models/telemetry_point.dart';

void main() {
  test('ponto aprovado corresponde à geometria e ao lado das passagens', () {
    final input = File('build/alert-audit-point-input.json');
    final entries = jsonDecode(input.readAsStringSync()) as List;
    final now = DateTime.now();
    final result = <Map<String, dynamic>>[];
    for (final raw in entries) {
      final d = Map<String, dynamic>.from(raw as Map);
      final row = <String, dynamic>{
        'routeId': d['routeId'],
        'validGeometry': false,
        'passes': <Map<String, dynamic>>[],
      };
      try {
        final config = Map<String, dynamic>.from(d['configuration'] as Map);
        for (final key in ['validoDe', 'validoAte']) {
          config[key] = Timestamp.fromDate(
            DateTime.parse(config[key] as String),
          );
        }
        final link = OperationalCollectionLink.fromMap(config);
        final p = d['pickup'] as Map;
        final point = TelemetryPoint(
          latitude: (p['latitude'] as num).toDouble(),
          longitude: (p['longitude'] as num).toDouble(),
          accuracy: (p['precisao'] as num).toDouble(),
          timestamp: now,
        );
        row['validGeometry'] = true;
        row['configuredToday'] = link.available(now);
        for (final passId in (d['passIds'] as List)) {
          final matches = link.matcher.passes
              .where((pass) => pass.id == passId)
              .toList();
          final match = link.matcher.match(
            point,
            now,
            activePassId: passId as String,
          );
          (row['passes'] as List).add({
            'passId': passId,
            'passExists': matches.length == 1,
            'matchedStreet': match != null,
            'servedSide':
                matches.length == 1 &&
                match != null &&
                matches.single.serves(match.position),
          });
        }
      } catch (_) {
        row['configurationNeedsReview'] = true;
      }
      result.add(row);
    }
    File('build/alert-audit-point-validation.json').writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert({
        'checkedAt': now.toUtc().toIso8601String(),
        'readOnly': true,
        'results': result,
      }),
    );
    expect(entries, isNotEmpty);
  });
}
