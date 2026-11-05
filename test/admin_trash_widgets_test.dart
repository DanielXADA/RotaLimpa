import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:coleta_gps/screens/admin_management_screen.dart';
import 'package:coleta_gps/screens/admin_confirmation_dialog.dart';
import 'package:coleta_gps/utils/app_theme.dart';
import 'admin_trash_service_test.dart' as fixture;
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

void main() {
  setUpAll(() async {
    if (const bool.fromEnvironment('CAPTURE_ADMIN_TRASH')) {
      const fontDir = String.fromEnvironment(
        'FONT_DIR',
        defaultValue:
            'D:/Desenvolvimento/ferramentas/flutter/bin/cache/artifacts/material_fonts',
      );
      for (final entry in {
        'Roboto': 'roboto-regular.ttf',
        'MaterialIcons': 'materialicons-regular.otf',
      }.entries) {
        final loader = FontLoader(entry.key)
          ..addFont(
            File(
              '$fontDir/${entry.value}',
            ).readAsBytes().then((bytes) => ByteData.sublistView(bytes)),
          );
        await loader.load();
      }
    }
  });
  testWidgets('página completa rola em tela pequena com fonte ampliada', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final db = fixture.MemoryDb();
    db.docs['veiculos/demo'] = {
      'nome': 'Caminhão de demonstração',
      'arquivado': true,
      'ativo': false,
    };
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(administrative: true),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(1.8)),
          child: child!,
        ),
        home: AdminManagementScreen(firestore: db),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.text('Excluir definitivamente'),
      220,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Excluir definitivamente'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Lixeira usa os componentes reais com dados fictícios', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final db = fixture.MemoryDb();
    db.docs['veiculos/demo'] = {
      'nome': 'Caminhão de demonstração',
      'arquivado': true,
      'ativo': false,
    };
    final boundary = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(administrative: true),
        home: RepaintBoundary(
          key: boundary,
          child: AdminManagementScreen(firestore: db, embedded: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Restaurar'), findsOneWidget);
    if (const bool.fromEnvironment('CAPTURE_ADMIN_TRASH')) {
      await tester.runAsync(() async {
        final render =
            boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final picture = await render.toImage(pixelRatio: 1.5);
        final bytes = await picture.toByteData(format: ui.ImageByteFormat.png);
        await Directory('build/admin-trash-preview').create(recursive: true);
        await File(
          'build/admin-trash-preview/lixeira.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
        picture.dispose();
      });
    }
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'Lixeira oferece restaurar e excluir; pendência bloqueia restauração',
    (tester) async {
      var restored = 0, purged = 0;
      Widget app(bool pending) => MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: AdminTrashCard(
              data: const {'nome': 'Motorista de demonstração'},
              id: 'example',
              archived: true,
              pending: pending,
              busy: false,
              onRestore: () => restored++,
              onPurge: () => purged++,
              deleteButton: const SizedBox(),
            ),
          ),
        ),
      );
      await tester.pumpWidget(app(false));
      await tester.tap(find.text('Restaurar'));
      await tester.tap(find.text('Excluir definitivamente'));
      expect(restored, 1);
      expect(purged, 1);
      await tester.pumpWidget(app(true));
      expect(
        tester.widget<OutlinedButton>(find.byType(OutlinedButton)).onPressed,
        isNull,
      );
      expect(find.text('Retomar exclusão'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'confirmação definitiva exige nome exato e cabe em tela pequena',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => confirmAdminAction(
                  context,
                  title: 'Excluir definitivamente',
                  detail: 'O registro será removido do banco de dados.',
                  confirmationText: 'Caminhão 05',
                ),
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Nome do cadastro'),
        'Caminhão 05',
      );
      await tester.pump();
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNotNull,
      );
      expect(find.text('Senha administrativa'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Voltar'));
      await tester.pumpAndSettle();
    },
  );
}
