import 'admin_workspace_screen.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'login_screen.dart';

bool hasAdminClaim(Map<String, dynamic>? claims) => claims?['admin'] == true;

class AdminDashboardScreen extends StatelessWidget {
  const AdminDashboardScreen({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
    stream: FirebaseAuth.instance.authStateChanges(),
    builder: (context, session) {
      if (session.connectionState == ConnectionState.waiting) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      final user = session.data;
      if (user == null) return const LoginScreen();
      return FutureBuilder<IdTokenResult>(
        future: user.getIdTokenResult(true),
        builder: (context, token) {
          if (token.connectionState != ConnectionState.done) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          if (token.hasError || !hasAdminClaim(token.data?.claims)) {
            return Scaffold(
              appBar: AppBar(title: const Text('Administração')),
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Esta conta não possui permissão administrativa.',
                    ),
                    TextButton(
                      onPressed: () => FirebaseAuth.instance.signOut(),
                      child: const Text('Entrar com outra conta'),
                    ),
                  ],
                ),
              ),
            );
          }
          return const AdminWorkspaceScreen();
        },
      );
    },
  );
}
