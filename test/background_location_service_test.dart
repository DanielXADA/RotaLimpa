import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:coleta_gps/core/services/background_location_service.dart';

class LocationPlatform extends GeolocatorPlatform {
  bool enabled = true;
  LocationPermission permission = LocationPermission.whileInUse;
  LocationSettings? settings;
  final positions = StreamController<Position>.broadcast();
  @override
  Future<bool> isLocationServiceEnabled() async => enabled;
  @override
  Future<LocationPermission> checkPermission() async => permission;
  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) {
    settings = locationSettings;
    return positions.stream;
  }
}

void main() {
  late GeolocatorPlatform original;
  late LocationPlatform platform;
  setUp(() {
    original = GeolocatorPlatform.instance;
    platform = LocationPlatform();
    GeolocatorPlatform.instance = platform;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
  });
  tearDown(() async {
    GeolocatorPlatform.instance = original;
    debugDefaultTargetPlatformOverride = null;
    await platform.positions.close();
  });
  test(
    'Android ativa serviço com notificação e processamento com tela apagada',
    () async {
      final service = BackgroundLocationService();
      await service.startService();
      final settings = platform.settings as AndroidSettings;
      expect(settings.foregroundNotificationConfig, isNotNull);
      expect(settings.foregroundNotificationConfig!.enableWakeLock, isTrue);
      expect(settings.foregroundNotificationConfig!.setOngoing, isTrue);
      expect(settings.intervalDuration, const Duration(seconds: 5));
      expect(service.isRunning, isTrue);
      await service.stopService();
      expect(service.isRunning, isFalse);
      expect(platform.positions.hasListener, isFalse);
      service.dispose();
    },
  );
  test('permissão negada permanentemente não inicia rastreamento', () async {
    platform.permission = LocationPermission.deniedForever;
    final service = BackgroundLocationService();
    await expectLater(service.startService(), throwsException);
    expect(service.isRunning, isFalse);
    expect(platform.settings, isNull);
    service.dispose();
  });
  test('localização desligada não inicia rastreamento', () async {
    platform.enabled = false;
    final service = BackgroundLocationService();
    await expectLater(service.startService(), throwsException);
    expect(service.isRunning, isFalse);
    service.dispose();
  });
}
