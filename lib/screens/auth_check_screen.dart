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

  @override
  void initState() {
    super.initState();
    verificarUsuario();
  }

  Future<void> verificarUsuario() async {
    await Future.delayed(const Duration(milliseconds: 300));

    final usuario = authService.usuarioAtual;

    if (!mounted) return;

    if (usuario == null) {
      Navigator.of(context).pushReplacementNamed(AppRoutes.login);
      return;
    }

    String tipo = 'motorista';
    String? nome;

    try {
      final doc = await FirebaseFirestore.instance
          .collection('usuarios')
          .doc(usuario.uid)
          .get();
      if (doc.exists) {
        final data = doc.data();
        tipo = data?['tipo']?.toString().toLowerCase() ?? 'motorista';
        nome = data?['nome']?.toString();
      }
    } catch (_) {
      // Fallback gracioso caso offline
    }

    if (!mounted) return;

    if (tipo == 'cidadao') {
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
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
