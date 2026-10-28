import 'admin_platform_capabilities_stub.dart'
    if (dart.library.js_interop) 'admin_platform_capabilities_web.dart';

class AdminPlatformStatus {
  const AdminPlatformStatus({
    required this.online,
    required this.installable,
    required this.installed,
    required this.updateAvailable,
  });

  final bool online;
  final bool installable;
  final bool installed;
  final bool updateAvailable;

  @override
  bool operator ==(Object other) =>
      other is AdminPlatformStatus &&
      online == other.online &&
      installable == other.installable &&
      installed == other.installed &&
      updateAvailable == other.updateAvailable;

  @override
  int get hashCode =>
      Object.hash(online, installable, installed, updateAvailable);
}

abstract interface class AdminPlatformCapabilities {
  AdminPlatformStatus readStatus();
  Future<bool> install();
  void reload();
}

AdminPlatformCapabilities createAdminPlatformCapabilities() =>
    createPlatformCapabilities();
