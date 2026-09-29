import 'package:coleta_gps/app/app_routes.dart';
import 'package:coleta_gps/screens/login_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget criarWidgetTestavel() {
    return MaterialApp(
      initialRoute: AppRoutes.login,
      routes: {
        AppRoutes.login: (context) => const LoginScreen(),
        AppRoutes.register: (context) =>
            const Scaffold(body: Text('Tela de Cadastro Stepper')),
      },
    );
  }

  group('LoginScreen - UX e Navegação de Autenticação', () {
    testWidgets(
        'Modo Login exibe "Entrar", "Não tem conta? Cadastre-se" e "Esqueceu a senha?"',
        (tester) async {
      await tester.pumpWidget(criarWidgetTestavel());
      await tester.pump();

      // Botão principal no Modo Login
      expect(find.widgetWithText(ElevatedButton, 'Entrar'), findsOneWidget);

      // Botão/Link secundário de cadastro
      expect(find.textContaining('Não tem conta?'), findsOneWidget);
      expect(find.textContaining('Cadastre-se'), findsOneWidget);

      // Botão Esqueceu a senha
      expect(find.text('Esqueceu a senha?'), findsOneWidget);
    });

    testWidgets(
        'Clicar em "Cadastre-se" navega para a rota de cadastro multi-step (AppRoutes.register)',
        (tester) async {
      await tester.pumpWidget(criarWidgetTestavel());
      await tester.pump();

      // Clica no link para abrir o fluxo de cadastro
      final botaoCadastrar = find.textContaining('Cadastre-se');
      await tester.tap(botaoCadastrar);
      await tester.pumpAndSettle();

      // Deve ter navegado para a rota do Stepper de registro
      expect(find.text('Tela de Cadastro Stepper'), findsOneWidget);
    });

    testWidgets(
        'Clicar em "Esqueceu a senha?" exibe SnackBar informativo',
        (tester) async {
      await tester.pumpWidget(criarWidgetTestavel());
      await tester.pump();

      await tester.tap(find.text('Esqueceu a senha?'));
      await tester.pump(); // Inicia exibição do SnackBar

      expect(
        find.text('Funcionalidade de recuperação de senha em desenvolvimento'),
        findsOneWidget,
      );
    });

    testWidgets(
        'Digitar no campo de e-mail descarta SnackBar ativo imediatamente',
        (tester) async {
      await tester.pumpWidget(criarWidgetTestavel());
      await tester.pump();

      // Abre o SnackBar
      await tester.tap(find.text('Esqueceu a senha?'));
      await tester.pump();
      expect(
        find.text('Funcionalidade de recuperação de senha em desenvolvimento'),
        findsOneWidget,
      );

      // Digita no campo de e-mail
      final campoEmail = find.byType(TextField).first;
      await tester.enterText(campoEmail, 'm');
      await tester.pump();

      // SnackBar deve ter sido escondido
      expect(
        find.text('Funcionalidade de recuperação de senha em desenvolvimento'),
        findsNothing,
      );
    });
  });
}
