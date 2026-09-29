import 'package:flutter/material.dart';

import '../app/app_routes.dart';
import '../models/collection_route_model.dart';
import '../services/auth_service.dart';
import '../services/route_service.dart';
import '../features/tracking/presentation/widgets/app_drawer.dart';
import '../utils/app_colors.dart';
import 'route_map_screen.dart';

/// Carrega a rota do motorista autenticado ou exibe o Empty State caso não haja rota atribuída.
class DriverMapScreen extends StatefulWidget {
  final String? emailUsuario;
  final RouteService routeService;

  DriverMapScreen({super.key, this.emailUsuario, RouteService? routeService})
      : routeService = routeService ?? RouteService();

  @override
  State<DriverMapScreen> createState() => _DriverMapScreenState();
}

class _DriverMapScreenState extends State<DriverMapScreen> {
  Future<CollectionRouteModel?>? _rotaFuture;
  bool _usandoDemonstracao = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _rotaFuture ??= _buscarRota();
  }

  Future<CollectionRouteModel?> _buscarRota() {
    return widget.routeService.buscarRotaPorEmail(
      _emailDaRota(),
      criarRotaPadraoSeVazio: _usandoDemonstracao,
    );
  }

  void _recarregarRota() {
    setState(() {
      _usandoDemonstracao = false;
      _rotaFuture = _buscarRota();
    });
  }

  void _carregarRotaDemonstracao() {
    setState(() {
      _usandoDemonstracao = true;
      _rotaFuture = widget.routeService.buscarRotaPorEmail(
        _emailDaRota(),
        criarRotaPadraoSeVazio: true,
      );
    });
  }

  Future<void> _sair(BuildContext context) async {
    await AuthService().sair();
    if (!context.mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil(
      AppRoutes.login,
      (route) => false,
    );
  }

  String _emailDaRota() {
    final dados =
        ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
    return widget.emailUsuario ?? dados?['email']?.toString() ?? '';
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<CollectionRouteModel?>(
      future: _rotaFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: AppColors.background,
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: AppColors.primary),
                  SizedBox(height: 16),
                  Text(
                    'Consultando escala de rota...',
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        if (snapshot.hasError) {
          return Scaffold(
            backgroundColor: AppColors.background,
            appBar: AppBar(
              title: const Text('Rota Limpa'),
              actions: [
                IconButton(
                  icon: const Icon(Icons.logout_rounded),
                  onPressed: () => _sair(context),
                ),
              ],
            ),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      size: 56,
                      color: AppColors.error,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Erro ao carregar rota:\n${snapshot.error}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.textDark,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton.icon(
                      onPressed: _recarregarRota,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Tentar novamente'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final rotaDoUsuario = snapshot.data;

        // EMPTY STATE: Nenhuma rota atribuída ao motorista
        if (rotaDoUsuario == null) {
          return Scaffold(
            backgroundColor: AppColors.background,
            drawer: const AppDrawer(),
            appBar: AppBar(
              title: const Text('Rota Limpa'),
              actions: [
                IconButton(
                  tooltip: 'Sair da conta',
                  icon: const Icon(Icons.logout_rounded),
                  onPressed: () => _sair(context),
                ),
              ],
            ),
            body: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 32,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Container(
                    padding: const EdgeInsets.all(32),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.navy.withValues(alpha: 0.08),
                          blurRadius: 24,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.assignment_turned_in_outlined,
                            size: 42,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 24),
                        const Text(
                          'Nenhuma rota atribuída para o turno de hoje',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: AppColors.navy,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'A sua escala de coleta ainda não foi liberada pela central de operações para ${_emailDaRota()}.\n\nAssim que o encarregado definir seu itinerário de hoje, a rota aparecerá aqui automaticamente.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 14,
                            height: 1.4,
                            color: AppColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 28),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: ElevatedButton.icon(
                            onPressed: _recarregarRota,
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text(
                              'VERIFICAR NOVAS ROTAS',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.8,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          height: 46,
                          child: OutlinedButton.icon(
                            onPressed: _carregarRotaDemonstracao,
                            icon: const Icon(Icons.play_circle_outline_rounded),
                            label: const Text(
                              'Carregar Rota de Demonstração',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.navy,
                              side: BorderSide(
                                color: AppColors.borderLight
                                    .withValues(alpha: 0.8),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        return RouteMapScreen(
          rotaInicialModel: rotaDoUsuario,
          modoPrincipal: true,
        );
      },
    );
  }
}