import 'package:coleta_gps/features/auth/presentation/cubit/auth_state.dart';
import 'package:coleta_gps/features/tracking/presentation/widgets/app_drawer.dart';
import 'package:coleta_gps/screens/citizen_dashboard_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Role-Based Routing - Modelagem de Estado', () {
    test('AuthSuccess deve diferenciar motorista e cidadao corretamente', () {
      const stateMotorista = AuthSuccess(
        email: 'motorista@urbana.com',
        userId: 'uid_motorista_1',
        tipoUsuario: 'motorista',
      );

      expect(stateMotorista.isMotorista, isTrue);
      expect(stateMotorista.isCidadao, isFalse);

      const stateCidadao = AuthSuccess(
        email: 'cidadao@belem.com',
        userId: 'uid_cidadao_1',
        tipoUsuario: 'cidadao',
      );

      expect(stateCidadao.isCidadao, isTrue);
      expect(stateCidadao.isMotorista, isFalse);
    });
  });

  group('AppDrawer - Design System & Navegação', () {
    testWidgets('AppDrawer exibe cabeçalho, itens de navegação e rodapé',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            drawer: AppDrawer(),
            body: Center(child: Text('Corpo Principal')),
          ),
        ),
      );

      // Abre o drawer
      final scaffoldState =
          tester.state<ScaffoldState>(find.byType(Scaffold));
      scaffoldState.openDrawer();
      await tester.pumpAndSettle();

      // Verifica itens do cabeçalho
      expect(find.byType(CircleAvatar), findsWidgets);

      // Verifica itens de navegação exigidos
      expect(find.text('Meu Perfil'), findsOneWidget);
      expect(find.text('Configurações'), findsOneWidget);
      expect(find.text('Histórico de Coletas'), findsOneWidget);
      expect(find.text('Sair da Conta'), findsOneWidget);

      // Verifica rodapé com Belém - PA
      expect(find.textContaining('Belém - PA'), findsOneWidget);
    });

    testWidgets('Clicar em "Meu Perfil" abre modal bottom sheet com detalhes',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            drawer: AppDrawer(),
            body: Center(child: Text('Corpo')),
          ),
        ),
      );

      final scaffoldState =
          tester.state<ScaffoldState>(find.byType(Scaffold));
      scaffoldState.openDrawer();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Meu Perfil'));
      await tester.pumpAndSettle();

      expect(find.text('Tipo de Conta: '), findsOneWidget);
      expect(find.text('Jurisdição: '), findsOneWidget);
      expect(find.text('Belém do Pará - PA'), findsOneWidget);
      expect(find.text('Fechar Detalhes'), findsOneWidget);
    });

    testWidgets(
        'Clicar em "Configurações" exibe fallback de GPS em Belém do Pará',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            drawer: AppDrawer(),
            body: Center(child: Text('Corpo')),
          ),
        ),
      );

      final scaffoldState =
          tester.state<ScaffoldState>(find.byType(Scaffold));
      scaffoldState.openDrawer();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Configurações'));
      await tester.pumpAndSettle();

      expect(find.text('Configurações do Sistema'), findsOneWidget);
      expect(find.text('Fallback de Localização GPS'), findsOneWidget);
      expect(
        find.text('Belém do Pará (-1.4557549, -48.4901799)'),
        findsOneWidget,
      );
      expect(find.text('Concluído'), findsOneWidget);
    });
  });

  group('CitizenDashboardScreen - Minha Coleta', () {
    testWidgets('Exibe cabeçalho, próxima coleta e dicas de descarte consciente',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: CitizenDashboardScreen(
            nome: 'Maria Silva',
            email: 'maria.silva@belem.pa.gov.br',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Minha Coleta'), findsOneWidget);
      expect(find.text('Olá, Maria Silva'), findsOneWidget);
      expect(find.text('MORADOR'), findsOneWidget);
      expect(find.text('Próxima Coleta Programada'), findsOneWidget);
      expect(find.text('Hoje à noite • a partir das 19:30'), findsOneWidget);
      expect(find.text('Dicas para o Descarte Consciente'), findsOneWidget);
      expect(find.text('Avisos de Proximidade'), findsOneWidget);
    });
  });
}
