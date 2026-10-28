import 'dart:js_interop';

import 'admin_platform_capabilities.dart';

@JS('rotaLimpaPwaIsOnline')
external JSBoolean _isOnline();

@JS('rotaLimpaPwaCanInstall')
external JSBoolean _canInstall();

@JS('rotaLimpaPwaIsInstalled')
external JSBoolean _isInstalled();

@JS('rotaLimpaPwaHasUpdate')
external JSBoolean _hasUpdate();

@JS('rotaLimpaPwaInstall')
external JSPromise<JSBoolean> _install();

@JS('rotaLimpaPwaReload')
external void _reload();

AdminPlatformCapabilities createPlatformCapabilities() =>
    const _WebPlatformCapabilities();

class _WebPlatformCapabilities implements AdminPlatformCapabilities {
  const _WebPlatformCapabilities();

  @override
  AdminPlatformStatus readStatus() => AdminPlatformStatus(
    online: _isOnline().toDart,
    installable: _canInstall().toDart,
    installed: _isInstalled().toDart,
    updateAvailable: _hasUpdate().toDart,
  );

  @override
  Future<bool> install() async => (await _install().toDart).toDart;

  @override
  void reload() => _reload();
}
