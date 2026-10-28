import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// Interface para gerenciar o serviço de localização contínua em segundo plano
/// (Foreground Service com notificação persistente).
abstract class IBackgroundLocationService {
  /// Inicia o serviço em primeiro plano (Foreground) para manter o GPS ativo
  /// mesmo com a tela do motorista apagada/bloqueada.
  Future<void> startService();

  /// Interrompe o serviço em primeiro plano.
  Future<void> stopService();

  /// Stream contínua de posições de GPS emitidas pelo serviço nativo.
  Stream<Position> get positionStream;

  /// Indica se o serviço de segundo plano está atualmente ativo.
  bool get isRunning;
}

/// Implementação padrão inicial baseada no [Geolocator].
/// Na fase de Foreground Service nativo avançado, integrará notificações
/// do sistema Android e background modes do iOS.
class BackgroundLocationService implements IBackgroundLocationService {
  StreamSubscription<Position>? _subscription;
  final _controller = StreamController<Position>.broadcast();
  bool _isRunning = false;

  @override
  bool get isRunning => _isRunning;

  @override
  Stream<Position> get positionStream => _controller.stream;

  @override
  Future<void> startService() async {
    if (_isRunning) return;

    if (!await Geolocator.isLocationServiceEnabled()) {
      throw Exception('Ative a localização do aparelho para iniciar a rota.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw Exception(
        'Permissão de GPS negada. Autorize a localização nas configurações do aplicativo.',
      );
    }
    final LocationSettings locationSettings =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? AndroidSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 5,
            intervalDuration: const Duration(seconds: 5),
            foregroundNotificationConfig: const ForegroundNotificationConfig(
              notificationTitle: 'Rota Limpa — rota em andamento',
              notificationText:
                  'Localização ativa durante o percurso. Pause ou finalize a rota para encerrar.',
              notificationChannelName: 'Rastreamento da coleta',
              enableWakeLock: true,
              setOngoing: true,
            ),
          )
        : const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 5,
          );
    _subscription =
        Geolocator.getPositionStream(locationSettings: locationSettings).listen(
          (position) {
            if (!_controller.isClosed) {
              _controller.add(position);
            }
          },
          onError: (error) {
            if (!_controller.isClosed) {
              _controller.addError(error);
            }
          },
        );

    _isRunning = true;
  }

  @override
  Future<void> stopService() async {
    await _subscription?.cancel();
    _subscription = null;
    _isRunning = false;
  }

  void dispose() {
    stopService();
    _controller.close();
  }
}
