import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:coleta_gps/screens/admin_driver_credentials_dialog.dart';
import 'package:coleta_gps/utils/app_theme.dart';
import 'package:coleta_gps/core/platform/driver_badge_printer.dart';
import 'driver_credential_service_test.dart'
    show MemoryCredentialsDb, TestCredentialAccount, fixture, oldPassword;

class _Printer implements DriverBadgePrinter {
  final documents = <String>[];
  bool fail = false;
  @override
  bool get supported => true;
  @override
  Future<void> printHtml(String html) async {
    if (fail) throw UnsupportedError('browser print unavailable');
    documents.add(html);
  }
}

void main() {
  testWidgets(
    'falha da impressão mostra orientação própria sem alterar a credencial',
    (tester) async {
      final db = MemoryCredentialsDb();
      final service = fixture(db, TestCredentialAccount());
      final printer = _Printer()..fail = true;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => AdminDriverCredentialsDialog(
                    uid: 'driver',
                    name: 'Motorista de teste',
                    service: service,
                    adminSession: Stream.value('admin'),
                    badgePrinter: printer,
                  ),
                ),
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Imprimir crachá'));
      await tester.tap(find.text('Imprimir crachá'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Não foi possível concluir a janela de impressão'),
        findsOneWidget,
      );
      expect(db.docs['credenciais_motoristas/driver']?['senha'], oldPassword);
      expect(db.docs['credenciais_motoristas/driver']?['pendente'], isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('impressão relê credencial atual sem usar senha antiga da tela', (
    tester,
  ) async {
    final db = MemoryCredentialsDb();
    final service = fixture(db, TestCredentialAccount());
    final printer = _Printer();
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => AdminDriverCredentialsDialog(
                  uid: 'driver',
                  name: 'Motorista de teste',
                  service: service,
                  adminSession: Stream.value('admin'),
                  badgePrinter: printer,
                ),
              ),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    db.docs['credenciais_motoristas/driver']!['senha'] = 'WXYZ6789';
    db.docs['credenciais_motoristas/driver']!['versao'] = 2;
    await tester.ensureVisible(find.text('Imprimir crachá'));
    await tester.tap(find.text('Imprimir crachá'));
    await tester.pumpAndSettle();
    expect(printer.documents, hasLength(1));
    expect(printer.documents.single, contains('WXYZ6789'));
    expect(printer.documents.single, isNot(contains(oldPassword)));
    expect(find.byType(QrImageView), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('renovação concorrente impede impressão de QR indefinido', (
    tester,
  ) async {
    final db = MemoryCredentialsDb();
    final service = fixture(db, TestCredentialAccount());
    final printer = _Printer();
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => AdminDriverCredentialsDialog(
                  uid: 'driver',
                  name: 'Motorista de teste',
                  service: service,
                  adminSession: Stream.value('admin'),
                  badgePrinter: printer,
                ),
              ),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    db.docs['credenciais_motoristas/driver']!['pendente'] = {
      'operacaoId': 'pending',
      'loginId': 'RL-112233445566',
      'senha': 'WXYZ6789',
    };
    await tester.ensureVisible(find.text('Imprimir crachá'));
    await tester.tap(find.text('Imprimir crachá'));
    await tester.pumpAndSettle();
    expect(printer.documents, isEmpty);
    expect(find.text('Continuar renovação pendente'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'senha e QR começam ocultos; consulta é encerrada ao sair do aplicativo',
    (tester) async {
      final service = fixture(MemoryCredentialsDb(), TestCredentialAccount());
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(administrative: true),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => AdminDriverCredentialsDialog(
                    uid: 'driver',
                    name: 'Motorista de teste',
                    service: service,
                    adminSession: Stream.value('admin'),
                  ),
                ),
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();
      expect(find.byType(QrImageView), findsNothing);
      expect(find.textContaining(oldPassword), findsNothing);
      await tester.tap(find.text('Exibir senha e QR Code'));
      await tester.pumpAndSettle();
      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.textContaining(oldPassword), findsOneWidget);
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
      expect(find.byType(AdminDriverCredentialsDialog), findsNothing);
      expect(find.textContaining(oldPassword), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('consulta de credenciais suporta tela estreita e fonte ampliada', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final service = fixture(MemoryCredentialsDb(), TestCredentialAccount());
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(administrative: true),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(1.5)),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => AdminDriverCredentialsDialog(
                  uid: 'driver',
                  name:
                      'Motorista com nome bastante comprido para conferir o crachá',
                  service: service,
                  adminSession: Stream.value('admin'),
                ),
              ),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Exibir senha e QR Code'));
    await tester.tap(find.text('Exibir senha e QR Code'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('cadastro antigo não inventa uma senha recuperada', (
    tester,
  ) async {
    final service = fixture(
      MemoryCredentialsDb(),
      TestCredentialAccount(),
      vault: false,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => AdminDriverCredentialsDialog(
                  uid: 'driver',
                  name: 'Motorista antigo',
                  loginId: 'RL-AABBCCDDEEFF',
                  service: service,
                  adminSession: Stream.value('admin'),
                ),
              ),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    expect(find.text('Vincular credencial atual'), findsOneWidget);
    expect(find.byType(QrImageView), findsNothing);
    expect(find.textContaining(oldPassword), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
