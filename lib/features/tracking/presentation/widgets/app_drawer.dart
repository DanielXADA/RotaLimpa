import '../../../../screens/citizen_remote_test_screen.dart';
import '../../../../screens/citizen_pickup_point_screen.dart';
import '../../../../app/product_scope.dart';
import '../../../../screens/citizen_schedule_screen.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../../app/app_routes.dart';
import '../../../../screens/login_screen.dart';
import '../../../../screens/test_route_screen.dart';
import '../../../../screens/route_history_screen.dart';
import '../../../../screens/weekly_routes_screen.dart';
import '../../../../services/auth_service.dart';
import '../../../../utils/app_colors.dart';

/// Menu Lateral (Drawer) corporativo com Cabeçalho de Perfil, Role Badge,
/// itens de navegação estruturados e Design System com cantos arredondados.
class AppDrawer extends StatefulWidget {
  const AppDrawer({super.key});

  @override
  State<AppDrawer> createState() => _AppDrawerState();
}

class _AppDrawerState extends State<AppDrawer> {
  final AuthService _authService = AuthService();
  String _nome = 'Usuário';
  String _email = 'usuario@rotalimpa.com';
  String _tipo = 'motorista';
  bool _carregandoPerfil = true;
  bool get _motoristaDoProduto => switch (ProductScope.of(context)) {
    AppAudience.citizen => false,
    AppAudience.driver => true,
    _ => _tipo == 'motorista',
  };

  @override
  void initState() {
    super.initState();
    _carregarPerfilUsuario();
  }

  Future<void> _carregarPerfilUsuario() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        _email = user.email ?? _email;
        _nome = user.displayName ?? _extrairNomeDoEmail(_email);

        try {
          final doc = await FirebaseFirestore.instance
              .collection('usuarios')
              .doc(user.uid)
              .get();
          if (doc.exists && mounted) {
            final dados = doc.data();
            final nomeFirestore = dados?['nome']?.toString();
            final tipoFirestore = dados?['tipo']?.toString().toLowerCase();

            setState(() {
              if (nomeFirestore != null && nomeFirestore.isNotEmpty) {
                _nome = nomeFirestore;
              }
              if (tipoFirestore != null && tipoFirestore.isNotEmpty) {
                _tipo = tipoFirestore;
              }
              _carregandoPerfil = false;
            });
            return;
          }
        } catch (_) {
          // Fallback gracioso se offline ou sem permissão de leitura
        }
      }
    } catch (_) {
      // Ignora erro se FirebaseAuth não estiver inicializado em testes unitários
    }

    if (mounted) {
      setState(() {
        _carregandoPerfil = false;
      });
    }
  }

  String _extrairNomeDoEmail(String email) {
    if (!email.contains('@')) return 'Usuário';
    final prefixo = email.split('@').first;
    if (prefixo.isEmpty) return 'Usuário';
    return prefixo[0].toUpperCase() + prefixo.substring(1).replaceAll('.', ' ');
  }

  String _obterIniciais(String nome) {
    final partes = nome.trim().split(RegExp(r'\s+'));
    if (partes.length >= 2) {
      return '${partes[0][0]}${partes[1][0]}'.toUpperCase();
    } else if (partes.isNotEmpty && partes[0].isNotEmpty) {
      return partes[0][0].toUpperCase();
    }
    return 'U';
  }

  Future<void> _abrirTela(BuildContext context, WidgetBuilder builder) async {
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).pop();

    await Future<void>.delayed(Duration.zero);
    if (!context.mounted) return;

    await Navigator.of(context).push(MaterialPageRoute(builder: builder));
  }

  Future<void> _sairDoApp(BuildContext context) async {
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).pop();

    await Future<void>.delayed(Duration.zero);
    await _authService.sair();

    if (!context.mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  void _abrirModalPerfil(BuildContext context) {
    Navigator.of(context).pop(); // Fecha drawer
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _buildProfileBottomSheet(ctx),
    );
  }

  void _abrirModalConfiguracoes(BuildContext context) {
    Navigator.of(context).pop(); // Fecha drawer
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _buildSettingsBottomSheet(ctx),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMotorista = _motoristaDoProduto;

    return Drawer(
      backgroundColor: AppColors.surface,
      width: MediaQuery.sizeOf(context).width.clamp(280.0, 420.0) * .85,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(24)),
      ),
      child: SafeArea(
        child: Column(
          children: [
            // 1. Cabeçalho de Perfil com Avatar, Nome, E-mail e Role Badge
            _buildDrawerHeader(),

            const SizedBox(height: 12),

            // 2. Itens de Navegação com Cantos Arredondados
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                children: [
                  if (isMotorista) ...[
                    _buildNavItem(
                      icon: Icons.local_shipping_outlined,
                      title: 'Minha escala',
                      onTap: () {
                        Navigator.of(context).pop();
                        Navigator.of(context).pushNamed(AppRoutes.driverMap);
                      },
                    ),
                    _buildNavItem(
                      icon: Icons.calendar_month_rounded,
                      title: 'Rotas da Semana',
                      onTap: () =>
                          _abrirTela(context, (_) => WeeklyRoutesScreen()),
                    ),
                    _buildNavItem(
                      icon: Icons.history_rounded,
                      title: 'Histórico de Coletas',
                      onTap: () => _abrirTela(
                        context,
                        (_) => const RouteHistoryScreen(),
                      ),
                    ),
                    _buildNavItem(
                      icon: Icons.science_outlined,
                      title: 'Percurso de teste',
                      subtitle: 'Simulação controlada',
                      onTap: () =>
                          _abrirTela(context, (_) => const TestRouteScreen()),
                    ),
                  ] else ...[
                    _buildNavItem(
                      icon: Icons.dashboard_outlined,
                      title: 'Minha Coleta',
                      onTap: () {
                        Navigator.of(context).pop();
                        Navigator.of(
                          context,
                        ).pushNamed(AppRoutes.citizenDashboard);
                      },
                    ),
                    _buildNavItem(
                      icon: Icons.place_outlined,
                      title: 'Meu ponto de coleta',
                      onTap: () => _abrirTela(
                        context,
                        (_) => const CitizenPickupPointScreen(),
                      ),
                    ),
                    _buildNavItem(
                      icon: Icons.calendar_today_rounded,
                      title: 'Cronograma de Coleta',
                      onTap: () => _abrirTela(
                        context,
                        (_) => const CitizenScheduleScreen(),
                      ),
                    ),
                  ],

                  if (!isMotorista &&
                      const bool.fromEnvironment('PROXIMITY_TEST_ENABLED'))
                    _buildNavItem(
                      icon: Icons.science_outlined,
                      title: 'Teste de proximidade',
                      subtitle: 'Simulação controlada',
                      onTap: () => _abrirTela(
                        context,
                        (_) => const CitizenRemoteTestScreen(),
                      ),
                    ),

                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    child: Divider(color: AppColors.borderLight, height: 1),
                  ),

                  _buildNavItem(
                    icon: Icons.badge_outlined,
                    title: 'Meu Perfil',
                    onTap: () => _abrirModalPerfil(context),
                  ),

                  _buildNavItem(
                    icon: Icons.tune_rounded,
                    title: 'Configurações',
                    onTap: () => _abrirModalConfiguracoes(context),
                  ),

                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    child: Divider(color: AppColors.borderLight, height: 1),
                  ),

                  _buildNavItem(
                    icon: Icons.logout_rounded,
                    title: 'Sair da Conta',
                    textColor: AppColors.error,
                    iconColor: AppColors.error,
                    onTap: () => _sairDoApp(context),
                  ),

                  const SizedBox(height: 16),
                  const Center(
                    child: Text(
                      'Rota Limpa Mobile v1.0.0 • Belém - PA',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textMuted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawerHeader() {
    final isMotorista = _motoristaDoProduto;
    final roleTitle = isMotorista ? 'MOTORISTA' : 'MORADOR';
    final roleIcon = isMotorista
        ? Icons.local_shipping_rounded
        : Icons.person_pin_circle_rounded;
    final roleColor = isMotorista
        ? AppColors.secondary
        : const Color(0xFF64B5F6);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(
        color: AppColors.navy,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: 0.2),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Branding oficial compacto (IcoAplicativo.jpg)
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.asset(
                  'assets/images/icone_cidadao.png',
                  width: 44,
                  height: 44,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(width: 10),
              const Text(
                'ROTA LIMPA',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          Row(
            children: [
              // Avatar com borda e iniciais estilizadas
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.4),
                    width: 2.5,
                  ),
                ),
                child: CircleAvatar(
                  radius: 24,
                  backgroundColor: AppColors.primary,
                  child: Text(
                    _obterIniciais(_nome),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),

              // Role Badge Pill
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: roleColor.withValues(alpha: 0.4),
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(roleIcon, size: 14, color: roleColor),
                    const SizedBox(width: 6),
                    Text(
                      roleTitle,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: roleColor,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Nome do Usuário
          Text(
            _carregandoPerfil ? 'Carregando...' : _nome,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.2,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),

          const SizedBox(height: 3),

          // E-mail do Usuário
          Text(
            _email,
            style: const TextStyle(
              color: AppColors.borderLight,
              fontSize: 12.5,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildNavItem({
    required IconData icon,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
    Color? textColor,
    Color? iconColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: ListTile(
        selected:
            (title == 'Minha Coleta' &&
                ModalRoute.of(context)?.settings.name ==
                    AppRoutes.citizenDashboard) ||
            (title == 'Minha escala' &&
                ModalRoute.of(context)?.settings.name == AppRoutes.driverMap),
        selectedTileColor: AppColors.mint,
        minVerticalPadding: 12,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        tileColor: Colors.transparent,
        hoverColor: AppColors.background,
        splashColor: AppColors.primary.withValues(alpha: 0.08),
        leading: Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: (iconColor ?? AppColors.blueDark).withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 18, color: iconColor ?? AppColors.blueDark),
        ),
        title: Text(
          title,
          style: TextStyle(
            color: textColor ?? AppColors.textDark,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: subtitle != null
            ? Text(
                subtitle,
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 11,
                ),
              )
            : null,
        trailing: const Icon(
          Icons.chevron_right_rounded,
          size: 16,
          color: AppColors.borderMedium,
        ),
        onTap: onTap,
      ),
    );
  }

  Widget _buildProfileBottomSheet(BuildContext context) {
    final isMotorista = _motoristaDoProduto;

    return Container(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: AppColors.borderMedium.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: AppColors.primary,
                child: Text(
                  _obterIniciais(_nome),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _nome,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppColors.navy,
                      ),
                    ),
                    Text(
                      _email,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Divider(),
          const SizedBox(height: 12),
          _buildInfoRow('Tipo de Conta', isMotorista ? 'Motorista' : 'Morador'),
          _buildInfoRow('Jurisdição', 'Belém do Pará - PA'),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.navy,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Fechar Detalhes'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsBottomSheet(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: AppColors.borderMedium.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Row(
            children: [
              Icon(Icons.tune_rounded, color: AppColors.navy, size: 24),
              SizedBox(width: 10),
              Text(
                'Configurações do Sistema',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.navy,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 8),
          _buildSettingTile(
            icon: Icons.gps_fixed_rounded,
            title: 'Fallback de Localização GPS',
            subtitle: 'Belém do Pará (-1.4557549, -48.4901799)',
          ),
          _buildSettingTile(
            icon: Icons.cloud_done_rounded,
            title: 'Sincronização em Tempo Real',
            subtitle: 'Snapshots Firestore ativos (Node.js ↔ Flutter)',
          ),
          _buildSettingTile(
            icon: Icons.shield_outlined,
            title: 'Controle de Acesso por Perfil (RBAC)',
            subtitle: 'Segregação ativa (Motorista vs Morador)',
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Concluído'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$label: ',
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 13,
              color: AppColors.textDark,
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSettingTile({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: AppColors.navy.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: AppColors.navy, size: 20),
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: AppColors.navy,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
      ),
    );
  }
}
