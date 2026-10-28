// Somente validação local: nenhum Firebase, GPS real ou documento de produção.
import 'dart:async';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:coleta_gps/core/services/background_location_service.dart';
import 'package:coleta_gps/features/tracking/domain/repositories/i_tracking_repository.dart';
import 'package:coleta_gps/features/tracking/domain/models/vehicle_telemetry.dart';
import 'package:coleta_gps/features/tracking/data/repositories/tracking_session_store.dart';
import 'package:coleta_gps/features/tracking/presentation/cubit/tracking_cubit.dart';
import 'package:coleta_gps/features/tracking/presentation/cubit/tracking_state.dart';

class SessionFixtureRepository implements ITrackingRepository {
  @override
  Future<void> atualizarPosicaoAtiva(VehicleTelemetry value) async {}
  @override
  Future<int> get pingsOfflinePendentes async => 0;
  @override
  Future<int> sincronizarPingsOffline() async => 0;
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('Operação inesperada na validação local');
}

class SessionFixtureGps implements IBackgroundLocationService {
  final controller = StreamController<Position>.broadcast();
  @override
  bool isRunning = false;
  @override
  Stream<Position> get positionStream => controller.stream;
  @override
  Future<void> startService() async {
    isRunning = true;
  }

  @override
  Future<void> stopService() async {
    isRunning = false;
  }

  void point(double lat) => controller.add(
    Position(
      latitude: lat,
      longitude: -48.49,
      timestamp: DateTime.now(),
      accuracy: 5,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    ),
  );
}

class SessionFixtureCubit extends TrackingCubit {
  SessionFixtureCubit(
    TrackingSessionStore store,
    SessionFixtureGps gps, {
    super.gpsTeste,
  }) : super(
         repository: SessionFixtureRepository(),
         locationService: gps,
         sessionStore: store,
       );
  void seed({
    String email = 'local@example.com',
    String routeId = 'local-session',
  }) => emit(
    TrackingState(
      motoristaEmail: email,
      veiculo: 'Teste local',
      rotaId: routeId,
      rotaDetalhada: const [
        LatLng(-1.45, -48.49),
        LatLng(-1.451, -48.49),
        LatLng(-1.452, -48.49),
      ],
      pontosConcluidos: const [false, false, false],
      posicaoAtual: const LatLng(-1.45, -48.49),
    ),
  );
}

Future<void> collectSessionFixture(
  SessionFixtureCubit cubit,
  SessionFixtureGps gps,
) async {
  await cubit.iniciarRastreamento();
  gps.point(-1.45);
  await Future<void>.delayed(const Duration(milliseconds: 100));
  gps.point(-1.451);
  await Future<void>.delayed(const Duration(milliseconds: 100));
  await cubit.pausarRastreamento();
}
