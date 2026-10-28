import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../tracking/domain/models/telemetry_point.dart';
import '../data/operational_collection_link.dart';

class PickupProgramEntry {
  const PickupProgramEntry(this.line, this.link, this.passIds);
  final String line;
  final OperationalCollectionLink link;
  final List<String> passIds;
}

/// Associação por geometria revisada e lado; reúne dias sem apagar linhas distintas.
class PickupProgram {
  static List<PickupProgramEntry> resolve(
    Iterable<OperationalCollectionLink> links,
    TelemetryPoint pickup,
    DateTime now,
  ) {
    final entries = <PickupProgramEntry>[];
    for (final link in links) {
      if (now.isBefore(link.start) || !now.isBefore(link.end)) continue;
      final matches = <String>[];
      for (final pass in link.matcher.passes) {
        if (!pass.serves(LatLng(pickup.latitude, pickup.longitude))) continue;
        if (link.matcher.match(pickup, now, activePassId: pass.id) != null) {
          matches.add(pass.id);
        }
      }
      if (matches.isNotEmpty) {
        entries.add(PickupProgramEntry(link.routeId, link, matches));
      }
    }
    return entries;
  }

  static List<int> days(Iterable<PickupProgramEntry> entries) =>
      entries.expand((e) => e.link.days).toSet().toList()..sort();
}
