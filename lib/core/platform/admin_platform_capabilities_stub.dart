import 'admin_platform_capabilities.dart';

AdminPlatformCapabilities createPlatformCapabilities() =>
    const _UnsupportedPlatformCapabilities();

class _UnsupportedPlatformCapabilities implements AdminPlatformCapabilities {
  const _UnsupportedPlatformCapabilities();

  @override
  AdminPlatformStatus readStatus() => const AdminPlatformStatus(
    online: true,
    installable: false,
    installed: false,
    updateAvailable: false,
  );

  @override
  Future<bool> install() async => false;

  @override
  void reload() {}
}
