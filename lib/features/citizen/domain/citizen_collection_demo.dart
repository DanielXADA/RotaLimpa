import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../tracking/domain/models/telemetry_point.dart';
import '../../tracking/domain/services/geo_routing_service.dart';
import '../../../models/saobras_tracking_fixture.dart';
import '../data/approved_collection_publisher.dart';
import '../data/public_collection_sample.dart';
import 'collection_approach.dart';
import 'collection_street_matcher.dart';
import 'citizen_approach_session.dart';

/// Percorre o contrato completo em memória. Não usa Firestore, GPS ou contas.
class CitizenCollectionDemo {
  CitizenCollectionDemo() {
    pass = fixture.passes.first;
    route = const GeoRoutingService().detalharRota(
      pass.geometry,
      intervaloMetros: 10,
    );
    final candidates = <int>[];
    final time = DateTime.utc(2026, 10, 5);
    for (var i = 0; i < route.length; i++) {
      if (fixture.matcher.match(_point(route[i], time), time)?.passId ==
          pass.id) {
        candidates.add(i);
      }
    }
    if (candidates.length < 4) {
      throw StateError('Sem pontos seguros para o teste.');
    }
    citizenPosition = route[candidates[(candidates.length * .7).floor()]];
  }
  final fixture = SaobrasTrackingFixture();
  final session = CitizenApproachSession();
  late final CollectionStreetPass pass;
  late final List<LatLng> route;
  late final LatLng citizenPosition;
  int cursor = 0, alerts = 0;
  bool paused = false;
  CollectionApproach approach = const CollectionApproach(
    ApproachStatus.unavailable,
  );
  LatLng? truckPosition;
  bool get finished => cursor >= route.length;
  bool get showMap => alerts > 0 && !paused && !finished && approach.eligible;
  String get streetName => fixture.streetNames[pass.id]!;
  TelemetryPoint _point(LatLng p, DateTime time) => TelemetryPoint(
    latitude: p.latitude,
    longitude: p.longitude,
    accuracy: 3,
    timestamp: time,
  );
  void step(DateTime now) {
    if (finished || paused) {
      return;
    }
    final position = route[cursor++];
    truckPosition = position;
    final sample = CollectionGpsAdapter(fixture.matcher).sample(
      _point(position, now),
      now: now,
      sessionId: 'simulacao-local-saobras',
      activePassId: pass.id,
    );
    if (sample == null) {
      session.accept(null, now);
      approach = const CollectionApproach(ApproachStatus.uncertainLocation);
      return;
    }
    final payload = ApprovedCollectionPublisher.payload(
      sample,
      CollectionPublicationStatus.collecting,
      now,
    );
    // Simula confirmação do servidor SOMENTE para o teste local.
    final publicSample = PublicCollectionSample.fromMap({
      ...payload,
      'atualizadoEm': Timestamp.fromDate(now),
    });
    session.accept(publicSample, now);
    final citizen = fixture.matcher.match(_point(citizenPosition, now), now);
    if (citizen == null) {
      approach = const CollectionApproach(ApproachStatus.uncertainLocation);
      return;
    }
    approach = session.evaluate(pass: pass, citizen: citizen, now: now);
    if (session.takeAlert(pass: pass, citizen: citizen, now: now)) {
      alerts++;
    }
  }

  void pause() {
    paused = true;
    session.disconnect();
  }

  void resume() {
    paused = false;
  }

  void reset() {
    cursor = 0;
    alerts = 0;
    paused = false;
    truckPosition = null;
    approach = const CollectionApproach(ApproachStatus.unavailable);
    session.reset();
  }
}
