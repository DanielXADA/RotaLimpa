import '../screens/citizen_schedule_screen.dart';
import 'product_scope.dart';
import '../screens/admin_dashboard_screen.dart';
import 'package:flutter/material.dart';

import '../screens/auth_check_screen.dart';
import '../screens/home_screen.dart';
import '../screens/login_screen.dart';
import '../screens/route_map_screen.dart';
import '../screens/route_report_screen.dart';
import '../screens/weekly_routes_screen.dart';
import '../screens/driver_map_screen.dart';
import '../screens/route_history_screen.dart';
import '../screens/citizen_dashboard_screen.dart';
import '../screens/citizen_map_screen.dart';
import '../features/registration/registration.dart';
import '../utils/app_theme.dart';
import 'app_routes.dart';

class AppWidget extends StatelessWidget {
  const AppWidget({super.key, this.audience = AppAudience.combined});
  final AppAudience audience;

  @override
  Widget build(BuildContext context) {
    return ProductScope(
      audience: audience,
      child: MaterialApp(
        title: audience.title,
        debugShowCheckedModeBanner: false,

        theme: AppTheme.build(
          administrative: audience == AppAudience.admin,
          citizen: audience == AppAudience.citizen,
        ),

        home: audience == AppAudience.admin
            ? const AdminDashboardScreen()
            : const AuthCheckScreen(),

        routes:
            <String, WidgetBuilder>{
              AppRoutes.admin: (context) => const AdminDashboardScreen(),
              AppRoutes.login: (context) => const LoginScreen(),
              AppRoutes.register: (context) =>
                  const RegistrationStepperScreen(),

              AppRoutes.home: (context) => const HomeScreen(),

              AppRoutes.weeklyRoutes: (context) =>
                  audience == AppAudience.citizen
                  ? const CitizenScheduleScreen()
                  : WeeklyRoutesScreen(),
              AppRoutes.citizenSchedule: (context) =>
                  const CitizenScheduleScreen(),

              AppRoutes.routeMap: (context) => const RouteMapScreen(),

              AppRoutes.routeReport: (context) => const RouteReportScreen(),

              // IMPORTANTE:
              // Esta tela recebe o e-mail enviado pelo AuthCheckScreen
              // e busca a rota do motorista.
              AppRoutes.driverMap: (context) => DriverMapScreen(),

              AppRoutes.routeHistory: (context) => const RouteHistoryScreen(),

              AppRoutes.citizenMap: (context) => const CitizenMapScreen(),
              AppRoutes.citizenDashboard: (context) =>
                  const CitizenDashboardScreen(),
            }.map(
              (route, builder) => MapEntry(
                route,
                (context) => audience.allowsRoute(route)
                    ? builder(context)
                    : const ProductAccessScreen(),
              ),
            ),
      ),
    );
  }
}
