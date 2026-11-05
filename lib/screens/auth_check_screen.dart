import '../app/product_scope.dart';
import 'citizen_welcome_screen.dart';
import '../widgets/citizen_splash.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../app/app_routes.dart';
import '../services/auth_service.dart';

class AuthCheckScreen extends StatefulWidget {
  const AuthCheckScreen({super.key});

  @override
  State<AuthCheckScreen> createState() => _AuthCheckScreenState();
}

class _AuthCheckScreenState extends State<AuthCheckScreen> {
  final AuthService authService = AuthService();
  bool profileUnavailable = false;

  @override
  void initState() {
    super.initState();
    verificarUsuario();
  }

  Future<void> verificarUsuario() async {
    if (mounted) {
      setState(() => profileUnavailable = false);
    }
    await Future.delayed(const Duration(milliseconds: 300));

    final usuario = authService.usuarioAtual;

    if (!mounted) return;

    if (usuario == null) {
      if (ProductScope.of(context) == AppAudience.citizen) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(builder: (_) => const CitizenWelcomeScreen()),
        );
        return;
      }
      Navigator.of(context).pushReplacementNamed(AppRoutes.login);
      return;
    }

    String tipo = 'cidadao';
    String? nome;

    try {
      final doc = await FirebaseFirestore.instance
          .collection('usuarios')
          .doc(usuario.uid)
          .get();
      if (!doc.exists) {
        throw StateError('Perfil da conta não encontrado.');
      }
      final data = doc.data();
      tipo = data?['tipo']?.toString().toLowerCase() ?? 'cidadao';
      nome = data?['nome']?.toString();
      if (tipo == 'motorista' &&
          (data?['ativo'] == false || data?['arquivado'] == true)) {
        await authService.sair();
        if (mounted) {
          Navigator.of(context).pushReplacementNamed(AppRoutes.login);
        }
        return;
      }
    } catch (_) {
      if (mounted) {
        setState(() => profileUnavailable = true);
      }
      return;
    }

    if (!mounted) return;

    if (tipo != 'motorista') {
      Navigator.of(context).pushReplacementNamed(
        AppRoutes.citizenDashboard,
        arguments: {
          'email': usuario.email ?? '',
          'nome': nome,
          'userId': usuario.uid,
        },
      );
    } else {
      Navigator.of(context).pushReplacementNamed(
        AppRoutes.driverMap,
        arguments: {
          'email': usuario.email ?? '',
          'nome': nome,
          'userId': usuario.uid,
        },
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (profileUnavailable) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.cloud_off_outlined, size: 48),
                  const SizedBox(height: 16),
                  const Text(
                    'Não foi possível confirmar o perfil desta conta.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Confira a conexão e tente novamente. O acesso só será liberado depois que o tipo de conta for confirmado.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: verificarUsuario,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Tentar novamente'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    final audience = ProductScope.of(context);
    if (audience == AppAudience.citizen) {
      return const CitizenSplash();
    }
    if (audience == AppAudience.driver) {
      return const CitizenSplash(
        assetPath: 'assets/images/splash_caminhao.png',
        semanticLabel: 'GPS RL',
      );
    }
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
