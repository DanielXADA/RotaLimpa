import 'package:flutter_test/flutter_test.dart';
import 'package:coleta_gps/app/product_scope.dart';
import 'package:coleta_gps/app/app_routes.dart';
import 'package:coleta_gps/screens/admin_dashboard_screen.dart';

void main() {
  test('Cada produto bloqueia telas de outras áreas', () {
    expect(AppAudience.driver.allowsRoute(AppRoutes.citizenMap), isFalse);
    expect(AppAudience.citizen.allowsRoute(AppRoutes.driverMap), isFalse);
    expect(AppAudience.admin.allowsRoute(AppRoutes.citizenDashboard), isFalse);
    expect(AppAudience.driver.allowsRoute(AppRoutes.driverMap), isTrue);
    expect(AppAudience.citizen.allowsRoute(AppRoutes.citizenMap), isTrue);
    expect(AppAudience.admin.allowsRoute(AppRoutes.admin), isTrue);
  });
  test('Cadastro público somente na área do cidadão', () {
    expect(AppAudience.driver.allowsRoute(AppRoutes.register), isFalse);
    expect(AppAudience.admin.allowsRoute(AppRoutes.register), isFalse);
    expect(AppAudience.citizen.allowsRoute(AppRoutes.register), isTrue);
  });
  test('Admin exige claim booleano, sem elevação por perfil', () {
    expect(hasAdminClaim(null), isFalse);
    expect(hasAdminClaim({'tipo': 'admin'}), isFalse);
    expect(hasAdminClaim({'admin': 'true'}), isFalse);
    expect(hasAdminClaim({'admin': true}), isTrue);
  });
}
