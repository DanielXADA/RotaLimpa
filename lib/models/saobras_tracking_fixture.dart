import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'saobras_tracking_test_data.dart';
import '../features/citizen/domain/collection_approach.dart';
import '../features/citizen/domain/collection_street_matcher.dart';

class SaobrasTrackingFixture {
  SaobrasTrackingFixture() {
    final data = saobrasTrackingTestData;
    List<LatLng> geometry(Object? value) => (value as List).map((p) {
      final pair = p as List;
      return LatLng((pair[0] as num).toDouble(), (pair[1] as num).toDouble());
    }).toList();
    passes = (data['passes'] as List)
        .map(
          (p) => CollectionStreetPass(
            id: p['id'],
            streetId: p['streetId'],
            revision: data['revision'],
            collecting: true,
            geometry: geometry(p['geometry']),
          ),
        )
        .toList();
    streetNames = {
      for (final p in data['passes'] as List)
        p['id'] as String: p['name'] as String,
    };
    final bounds = data['coverage'] as Map;
    matcher = CollectionStreetMatcher(
      passes: passes,
      referenceStreets: (data['roads'] as List)
          .map(
            (r) =>
                ReferenceStreet(id: r['id'], geometry: geometry(r['geometry'])),
          )
          .toList(),
      coverage: LatLngBounds(
        southwest: LatLng(bounds['south'], bounds['west']),
        northeast: LatLng(bounds['north'], bounds['east']),
      ),
    );
  }
  late final List<CollectionStreetPass> passes;
  late final Map<String, String> streetNames;
  late final CollectionStreetMatcher matcher;
}
