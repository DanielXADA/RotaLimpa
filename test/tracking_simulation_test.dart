import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:coleta_gps/features/tracking/domain/models/finalization_request.dart';
import 'package:coleta_gps/features/tracking/domain/models/vehicle_telemetry.dart';
import 'package:coleta_gps/features/tracking/domain/models/telemetry_point.dart';
import 'package:coleta_gps/features/tracking/presentation/widgets/route_bottom_summary.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:coleta_gps/core/services/background_location_service.dart';
import 'package:coleta_gps/features/tracking/domain/repositories/i_tracking_repository.dart';
import 'package:coleta_gps/features/tracking/presentation/cubit/tracking_cubit.dart';
import 'package:coleta_gps/features/tracking/presentation/cubit/tracking_state.dart';

class RecordingRepository implements ITrackingRepository {
  int calls = 0;
  @override
  dynamic noSuchMethod(Invocation invocation) {
    calls++;
    throw StateError('A simulação tentou acessar o repositório');
  }
}

class FakeLocation implements IBackgroundLocationService {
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
}

class SeededTrackingCubit extends TrackingCubit {
  SeededTrackingCubit(
    ITrackingRepository repository,
    IBackgroundLocationService locationService, {
    super.gpsTeste,
  }) : super(repository: repository, locationService: locationService);
  void seedRoute() => emit(
    const TrackingState(
      rotaDetalhada: [LatLng(-1.45, -48.49), LatLng(-1.451, -48.491)],
      pontosConcluidos: [false, false],
      posicaoAtual: LatLng(-1.45, -48.49),
      motorista: 'Motorista São Brás',
      motoristaEmail: 'saobras@example.com',
      veiculo: 'Caminhão 05',
    ),
  );
}

class RealFlowRepository extends RecordingRepository {
  final finalizations = <FinalizationRequest>[];
  @override
  Future<void> finalizarOperacao(FinalizationRequest request) async {
    finalizations.add(request);
    historyEmail = request.motoristaEmail;
    historyPoints = request.points.length;
    events.add('finalize');
  }

  final telemetry = <VehicleTelemetry>[];
  final events = <String>[];
  String? historyEmail;
  int? historyPoints;
  @override
  Future<void> atualizarPosicaoAtiva(VehicleTelemetry value) async {
    telemetry.add(value);
    events.add('ping');
  }

  @override
  Future<int> get pingsOfflinePendentes async => 0;
  @override
  Future<void> removerVeiculoAtivo(String veiculoId) async =>
      events.add('remove');
  @override
  Future<void> salvarHistoricoOperacao({
    required String rotaId,
    required String motoristaEmail,
    required String veiculoId,
    required List<TelemetryPoint> pontos,
    required DateTime inicio,
    required DateTime fim,
  }) async {
    historyEmail = motoristaEmail;
    historyPoints = pontos.length;
    events.add('history');
  }

  @override
  Future<int> sincronizarPingsOffline() async => 0;
}

class PendingRepository extends RealFlowRepository {
  @override
  Future<int> get pingsOfflinePendentes async => 1;
  @override
  Future<int> sincronizarPingsOffline() async =>
      throw TimeoutException('Sem rede');
}

Position gps(double latitude, double longitude) => Position(
  latitude: latitude,
  longitude: longitude,
  timestamp: DateTime.now(),
  accuracy: 5,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);

void main() {
  test(
    'não cria histórico ou conclui rota enquanto posições aguardam confirmação',
    () async {
      final repository = PendingRepository();
      final location = FakeLocation();
      final cubit = SeededTrackingCubit(repository, location)..seedRoute();
      await cubit.iniciarRastreamento();
      await cubit.atualizarSincronizacao();
      expect(cubit.state.pingsOfflinePendentes, 1);
      await cubit.finalizarRota();
      expect(repository.finalizations, isEmpty);
      expect(repository.events, isEmpty);
      expect(cubit.state.status, isNot(TrackingStatus.completed));
      expect(cubit.state.errorMessage, contains('Reconecte'));
      expect(cubit.state.isFinalizando, isFalse);
      await cubit.close();
      await location.controller.close();
    },
  );
  test(
    'GPS de teste recebe localização sem enviar telemetria nem histórico',
    () async {
      final repository = RecordingRepository();
      final location = FakeLocation();
      final cubit = SeededTrackingCubit(repository, location, gpsTeste: true)
        ..seedRoute();
      await cubit.iniciarRastreamento();
      expect(cubit.state.isPercursoTeste, isTrue);
      location.controller.add(gps(-1.45, -48.49));
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.pontosGpsRegistrados, 1);
      expect(cubit.state.desvioDetectado, isFalse);
      location.controller.add(gps(-1.47, -48.51));
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.desvioDetectado, isTrue);
      await cubit.finalizarRota();
      expect(cubit.state.status, TrackingStatus.completed);
      expect(repository.calls, 0);
      await cubit.close();
      await location.controller.close();
    },
  );
  test(
    'GPS ignora pausa e finaliza uma única vez com identidade correta',
    () async {
      final repository = RealFlowRepository();
      final location = FakeLocation();
      final cubit = SeededTrackingCubit(repository, location)..seedRoute();
      await cubit.finalizarRota();
      expect(repository.finalizations, isEmpty);
      await cubit.iniciarRastreamento();
      expect(location.isRunning, isTrue);
      location.controller.add(gps(-1.45, -48.49));
      await Future<void>.delayed(Duration.zero);
      expect(repository.telemetry.single.motoristaEmail, 'saobras@example.com');
      await cubit.alternarRastreamento();
      expect(location.isRunning, isFalse);
      final points = cubit.state.pontosGpsRegistrados;
      location.controller.add(gps(-1.451, -48.491));
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.pontosGpsRegistrados, points);
      await cubit.alternarRastreamento();
      location.controller.add(gps(-1.451, -48.491));
      await Future<void>.delayed(Duration.zero);
      await cubit.finalizarRota();
      await cubit.finalizarRota();
      expect(cubit.state.status, TrackingStatus.completed);
      expect(repository.finalizations, hasLength(1));
      expect(repository.historyEmail, 'saobras@example.com');
      expect(repository.historyPoints, 2);
      expect(repository.events.where((e) => e == 'finalize'), hasLength(1));
      expect(location.isRunning, isFalse);
      await cubit.close();
      await location.controller.close();
    },
  );

  testWidgets(
    'controles identificam teste, pausam e retomam sem zerar progresso',
    (tester) async {
      final repository = RecordingRepository();
      final location = FakeLocation();
      final cubit = SeededTrackingCubit(repository, location)..seedRoute();
      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider<TrackingCubit>.value(
            value: cubit,
            child: const Scaffold(
              body: Stack(children: [RouteBottomSummary()]),
            ),
          ),
        ),
      );
      await tester.tap(find.byTooltip('Detalhes do percurso'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Finalizar rota'),
            )
            .onPressed,
        isNull,
      );
      await tester.scrollUntilVisible(find.text('Simular percurso'), 150);
      await tester.tap(find.text('Simular percurso'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('TESTE'), findsOneWidget);
      await tester.tap(find.text('Pausar'));
      await tester.pump();
      final points = cubit.state.pontosGpsRegistrados;
      await tester.pump(const Duration(seconds: 2));
      expect(cubit.state.pontosGpsRegistrados, points);
      await tester.tap(find.text('Retomar'));
      await tester.pump();
      expect(cubit.state.pontosGpsRegistrados, points);
      await tester.pump(const Duration(milliseconds: 500));
      expect(cubit.state.pontosGpsRegistrados, greaterThan(points));
      await tester.tap(find.byTooltip('Detalhes do percurso'));
      await tester.pumpAndSettle();
      expect(find.text('Teste • sem registro de coleta'), findsOneWidget);
      await tester.ensureVisible(find.text('Encerrar teste'));
      await tester.tap(find.text('Encerrar teste'));
      await tester.pump();
      expect(cubit.state.status, TrackingStatus.completed);
      expect(repository.calls, 0);
      await tester.pumpWidget(const SizedBox());
      await cubit.close();
      await location.controller.close();
    },
  );

  testWidgets('troca de simulação para GPS limpa os dados de teste', (
    tester,
  ) async {
    final repository = RealFlowRepository();
    final location = FakeLocation();
    final cubit = SeededTrackingCubit(repository, location)..seedRoute();
    await cubit.simularPercurso();
    await tester.pump(const Duration(seconds: 2));
    expect(cubit.state.fimRota, isNotNull);
    await cubit.iniciarRastreamento();
    expect(cubit.state.isPercursoTeste, isFalse);
    expect(cubit.state.progresso, 0);
    expect(cubit.state.fimRota, isNull);
    location.controller.add(gps(-1.46, -48.50));
    await tester.pump();
    expect(cubit.state.distanciaTotalMetros, 0);
    expect(cubit.state.pontosGpsRegistrados, 1);
    await tester.runAsync(() => cubit.close());
    await tester.runAsync(() => location.controller.close());
  });
  testWidgets('simulação e finalização não gravam uma operação real', (
    tester,
  ) async {
    final repository = RecordingRepository();
    final location = FakeLocation();
    final cubit = SeededTrackingCubit(repository, location)..seedRoute();
    await cubit.simularPercurso();
    await tester.pump(const Duration(seconds: 2));
    expect(cubit.state.progresso, 1);
    expect(cubit.state.status, TrackingStatus.paused);
    await cubit.finalizarRota();
    expect(cubit.state.status, TrackingStatus.completed);
    expect(repository.calls, 0);
    await cubit.close();
    await location.controller.close();
  });

  testWidgets('pausar interrompe o avanço da simulação', (tester) async {
    final repository = RecordingRepository();
    final location = FakeLocation();
    final cubit = SeededTrackingCubit(repository, location)..seedRoute();
    await cubit.simularPercurso();
    await tester.pump(const Duration(milliseconds: 500));
    await cubit.pausarRastreamento();
    final points = cubit.state.pontosGpsRegistrados;
    await tester.pump(const Duration(seconds: 2));
    expect(cubit.state.pontosGpsRegistrados, points);
    expect(repository.calls, 0);
    await cubit.close();
    await location.controller.close();
  });
}
