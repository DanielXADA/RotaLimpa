import 'package:flutter/material.dart';
import 'app_routes.dart';

enum AppAudience { combined, driver, citizen, admin }

extension ProductPolicy on AppAudience {
  String get title => switch (this) {
    AppAudience.combined => 'Rota Limpa',
    AppAudience.driver => 'GPSColetaRT',
    AppAudience.citizen => 'Rota Limpa',
    AppAudience.admin => 'Rota Limpa • Administração',
  };
  bool get allowsRegistration =>
      this == AppAudience.combined || this == AppAudience.citizen;
  bool allowsRoute(String route) {
    if (route == AppRoutes.login) return true;
    if (route == AppRoutes.register) return allowsRegistration;
    if (this == AppAudience.combined) return route != AppRoutes.admin;
    if (this == AppAudience.admin) return route == AppRoutes.admin;
    if (this == AppAudience.citizen) {
      return {
        AppRoutes.citizenDashboard,
        AppRoutes.citizenMap,
        AppRoutes.citizenSchedule,
        AppRoutes.weeklyRoutes,
      }.contains(route);
    }
    return {
      AppRoutes.driverMap,
      AppRoutes.weeklyRoutes,
      AppRoutes.routeMap,
      AppRoutes.routeReport,
      AppRoutes.routeHistory,
    }.contains(route);
  }
}

class ProductScope extends InheritedWidget {
  const ProductScope({super.key, required this.audience, required super.child});
  final AppAudience audience;
  static AppAudience of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ProductScope>()?.audience ??
      AppAudience.combined;
  @override
  bool updateShouldNotify(ProductScope oldWidget) =>
      audience != oldWidget.audience;
}

class ProductAccessScreen extends StatelessWidget {
  const ProductAccessScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(ProductScope.of(context).title)),
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Esta conta ou tela pertence a outra área do Rota Limpa.',
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () => Navigator.of(
                context,
              ).pushNamedAndRemoveUntil(AppRoutes.login, (_) => false),
              child: const Text('Entrar com outra conta'),
            ),
          ],
        ),
      ),
    ),
  );
}
