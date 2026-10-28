import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class CitizenTestNotifications {
  static const _channel = MethodChannel('br.com.rotalimpa/notificacoes');
  Future<bool> requestPermission() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    return await _channel.invokeMethod<bool>('requestPermission') ?? false;
  }

  Future<bool> showDeviceTest() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    return await _channel.invokeMethod<bool>('showApproach', {
          'deviceTest': true,
        }) ??
        false;
  }

  Future<bool> showApproach({String stage = 'approaching'}) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    return await _channel.invokeMethod<bool>('showApproach', {
          'stage': stage,
        }) ??
        false;
  }
}
