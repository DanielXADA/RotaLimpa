import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:coleta_gps/screens/admin_driver_credentials_dialog.dart';
import 'package:coleta_gps/utils/app_theme.dart';
import 'driver_credential_service_test.dart'
    show MemoryCredentialsDb, TestCredentialAccount, fixture, oldPassword;

void main() {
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
