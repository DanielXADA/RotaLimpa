import 'package:flutter/material.dart';

import '../../../../screens/login_screen.dart';
import '../../../../screens/route_history_screen.dart';
import '../../../../screens/weekly_routes_screen.dart';
import '../../../../services/auth_service.dart';
import '../../../../utils/app_colors.dart';

class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key});

  Future<void> _abrirTela(BuildContext context, WidgetBuilder builder) async {
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).pop(); // Fecha o drawer com segurança

    await Future<void>.delayed(Duration.zero);
    if (!context.mounted) return;

    await Navigator.of(context).push(
      MaterialPageRoute(builder: builder),
    );
  }

  Future<void> _sairDoApp(BuildContext context) async {
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).pop();

    await Future<void>.delayed(Duration.zero);
    await AuthService().sair();

    if (!context.mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              color: AppColors.primary,
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.local_shipping,
                    color: Colors.white,
                    size: 46,
                  ),
                  SizedBox(height: 12),
                  Text(
                    'Rota Limpa',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Gestão de coleta urbana',
                    style: TextStyle(
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.calendar_month),
              title: const Text('Rotas da semana'),
              onTap: () => _abrirTela(context, (_) => WeeklyRoutesScreen()),
            ),
            ListTile(
              leading: const Icon(Icons.history),
              title: const Text('Histórico'),
              onTap: () => _abrirTela(context, (_) => const RouteHistoryScreen()),
            ),
            const Spacer(),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Sair'),
              onTap: () => _sairDoApp(context),
            ),
          ],
        ),
      ),
    );
  }
}
