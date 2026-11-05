// SDK sealed subtypes are restricted to these isolated widget-test doubles.
// ignore_for_file: subtype_of_sealed_class
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:coleta_gps/screens/admin_workspace_screen.dart';
import 'package:coleta_gps/core/platform/admin_platform_capabilities.dart';
import 'package:coleta_gps/utils/app_theme.dart';
import 'package:coleta_gps/widgets/admin_design.dart';
import 'package:coleta_gps/models/admin_schedule_calendar.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

class _Platform implements AdminPlatformCapabilities {
  _Platform(this.status);

  AdminPlatformStatus status;
  bool installCalled = false;

  @override
  Future<bool> install() async {
    installCalled = true;
    return true;
  }

  @override
  AdminPlatformStatus readStatus() => status;

  @override
  void reload() {}
}

class _User extends Fake implements User {
  @override
  String get uid => 'admin';
  @override
  String get email => 'gestor@example.com';
  @override
  String get displayName => 'Gestor de teste';
}

class _Auth extends Fake implements FirebaseAuth {
  @override
  User get currentUser => _User();
}

class _Metadata extends Fake implements SnapshotMetadata {
  @override
  bool get isFromCache => false;
}

class _Doc extends Fake implements QueryDocumentSnapshot<Map<String, dynamic>> {
  _Doc(this.id, this.value);
  @override
  final String id;
  final Map<String, dynamic> value;
  @override
  Map<String, dynamic> data() => value;
}

class _Snapshot extends Fake implements QuerySnapshot<Map<String, dynamic>> {
  _Snapshot(this.docs);
  @override
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs;
  @override
  SnapshotMetadata get metadata => _Metadata();
}

class _Collection extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  _Collection(this.values);
  final Map<String, Map<String, dynamic>> values;
  @override
  Query<Map<String, dynamic>> where(
    Object field, {
    Object? isEqualTo,
    Object? isNotEqualTo,
    Object? isLessThan,
    Object? isLessThanOrEqualTo,
    Object? isGreaterThan,
    Object? isGreaterThanOrEqualTo,
    Object? arrayContains,
    Iterable<Object?>? arrayContainsAny,
    Iterable<Object?>? whereIn,
    Iterable<Object?>? whereNotIn,
    bool? isNull,
  }) => _Collection(
    Map.fromEntries(values.entries.where((e) => e.value[field] == isEqualTo)),
  );
  @override
  Stream<QuerySnapshot<Map<String, dynamic>>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) => Stream.value(
    _Snapshot(values.entries.map((e) => _Doc(e.key, e.value)).toList()),
  );
}

class _Db extends Fake implements FirebaseFirestore {
  final values = <String, Map<String, Map<String, dynamic>>>{
    'veiculos': {
      'cam05': {
        'nome': 'Caminhão 05',
        'ativo': true,
        'escalaAtualId': 'escala',
      },
    },
    'usuarios': {
      'driver': {
        'nome': 'Motorista São Brás',
        'email': 'motorista@example.com',
        'tipo': 'motorista',
        'loginId': 'RL-DEMO01',
      },
      'citizen': {'nome': 'Cidadão não listado', 'tipo': 'morador'},
    },
    'escalas': {
      'escala': {
        'status': 'Ativa',
        'veiculoId': 'cam05',
        'motoristaUid': 'driver',
        'motorista': 'Motorista São Brás',
        'turno': 'Manhã',
      },
    },
    'cronogramas_publicos': {
      'canudos': {'bairro': 'Canudos', 'publicado': true},
    },
  };
  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      _Collection(values[path] ?? {});
}

Future<void> _render(
  WidgetTester tester,
  Size size, {
  AdminPlatformCapabilities? platform,
  _Db? db,
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.build(administrative: true),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: RepaintBoundary(
        key: const ValueKey('admin-preview'),
        child: AdminWorkspaceScreen(
          firestore: db ?? _Db(),
          auth: _Auth(),
          platformCapabilities: platform,
          mapBuilder: (_) => const ColoredBox(
            color: Color(0xffdbeafe),
            child: Center(child: Text('Mapa isolado para teste')),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 200));
}

void main() {
  setUpAll(() async {
    if (const bool.fromEnvironment('CAPTURE_STITCH')) {
      const dir =
          'D:/Desenvolvimento/ferramentas/flutter/bin/cache/artifacts/material_fonts';
      for (final e in {
        'Roboto': 'roboto-regular.ttf',
        'MaterialIcons': 'materialicons-regular.otf',
      }.entries) {
        final loader = FontLoader(e.key)
          ..addFont(
            File(
              '$dir/${e.value}',
            ).readAsBytes().then((b) => ByteData.sublistView(b)),
          );
        await loader.load();
      }
    }
  });
  testWidgets(
    'painel desktop navega para motoristas e filtra sem listar moradores',
    (tester) async {
      await _render(tester, const Size(1440, 1000));
      expect(tester.takeException(), isNull);
      expect(find.text('VEÍCULOS ATIVOS'), findsOneWidget);
      await tester.tap(find.text('Motoristas').first);
      await tester.pump();
      expect(find.text('Motorista São Brás'), findsWidgets);
      expect(find.text('Cidadão não listado'), findsNothing);
      await tester.enterText(find.byType(TextField), 'RL-DEMO01');
      await tester.pump();
      expect(find.text('Motorista São Brás'), findsWidgets);
      expect(find.text('ID GPS RL: RL-DEMO01'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'inexistente');
      await tester.pump();
      expect(find.text('Nenhum registro encontrado.'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('tela compacta abre navegação e permite alternar tema', (
    tester,
  ) async {
    await _render(tester, const Size(400, 850));
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Configurações'),
      180,
      scrollable: find
          .descendant(
            of: find.byType(Drawer),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.text('Configurações').first);
    await tester.pumpAndSettle();
    expect(find.text('Configurações da plataforma'), findsOneWidget);
    final toggle = find.byType(SwitchListTile);
    expect(tester.widget<SwitchListTile>(toggle).value, false);
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(toggle).value, true);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('informa falta de conexão e oferece instalação no desktop', (
    tester,
  ) async {
    final platform = _Platform(
      const AdminPlatformStatus(
        online: false,
        installable: true,
        installed: false,
        updateAvailable: false,
      ),
    );
    await _render(tester, const Size(1440, 1000), platform: platform);
    expect(find.text('Sem internet'), findsWidgets);
    expect(find.text('Instalar'), findsOneWidget);
    await tester.tap(find.text('Instalar'));
    await tester.pump();
    expect(platform.installCalled, isTrue);
    expect(
      find.text('Rota Limpa instalado. O atalho foi adicionado ao computador.'),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'cadastro em tela pequena com fonte ampliada permite consultar e voltar',
    (tester) async {
      await _render(tester, const Size(360, 640), textScale: 1.8);
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Motoristas'),
        140,
        scrollable: find
            .descendant(
              of: find.byType(Drawer),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await Scrollable.ensureVisible(
        tester.element(find.text('Motoristas')),
        alignment: .5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Motoristas').first);
      await tester.pumpAndSettle();
      expect(find.text('Motoristas e credenciais'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await Scrollable.ensureVisible(
        tester.element(find.text('Motorista São Brás')),
        alignment: .5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Motorista São Brás'));
      await tester.pumpAndSettle();
      expect(find.text('Dados do motorista'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'escala filtra turno e esconde registros da Lixeira sem alterar atribuição',
    (tester) async {
      final db = _Db();
      db.values['escalas']!['noite'] = {
        'linhaNome': 'Linha noturna',
        'status': 'Rascunho',
        'turno': 'Noite',
        'modoAtribuicao': 'reivindicacao',
      };
      db.values['escalas']!['removida'] = {
        'linhaNome': 'Escala na Lixeira',
        'status': 'Arquivada',
        'arquivado': true,
      };
      await _render(tester, const Size(1440, 1000), db: db);
      await tester.tap(find.text('Escalas de coleta').first);
      await tester.pumpAndSettle();
      expect(find.text('Escala na Lixeira'), findsNothing);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('Turno:Todos')),
        180,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .last,
      );
      final turn = find.byType(DropdownButtonFormField<String>).first;
      await tester.ensureVisible(turn);
      await tester.tap(turn);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Noite').last);
      await tester.pumpAndSettle();
      expect(find.text('Linha noturna'), findsOneWidget);
      expect(find.text('Responsável: Motorista São Brás'), findsNothing);
      expect(db.values['escalas']!['escala']!['status'], 'Ativa');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'editores preservam mapa amplo e controles acessíveis nos dois tamanhos',
    (tester) async {
      for (final size in [const Size(1440, 900), const Size(360, 640)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AdminMapWorkspace(
                children: [
                  const Expanded(
                    child: ColoredBox(key: ValueKey('map'), color: Colors.blue),
                  ),
                  SizedBox(
                    height: 290,
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          for (var i = 0; i < 15; i++) Text('Controle $i'),
                          FilledButton(
                            onPressed: () {},
                            child: const Text('Salvar percurso'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump();
        if (size.width > 1000) {
          expect(
            tester.getSize(find.byKey(const ValueKey('map'))).width,
            greaterThan(900),
          );
        }
        await tester.ensureVisible(find.text('Salvar percurso'));
        expect(tester.takeException(), isNull);
      }
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    },
  );

  testWidgets('percursos combinam busca e situação sem listar os arquivados', (
    tester,
  ) async {
    final db = _Db();
    db.values['percursos'] = {
      'teste': {
        'bairro': 'Canudos em revisão',
        'somenteTeste': true,
        'liberadoOperacao': false,
      },
      'ativo': {'bairro': 'Nazaré operacional', 'liberadoOperacao': true},
      'apagado': {'bairro': 'Percurso arquivado', 'arquivado': true},
    };
    await _render(tester, const Size(1440, 1000), db: db);
    await tester.tap(find.text('Percursos').first);
    await tester.pumpAndSettle();
    expect(find.text('Percurso arquivado'), findsNothing);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Liberados'));
    await tester.pumpAndSettle();
    expect(find.text('Nazaré operacional'), findsOneWidget);
    expect(find.text('Canudos em revisão'), findsNothing);
    await tester.enterText(find.byType(TextField), 'canudos');
    await tester.pumpAndSettle();
    expect(find.text('Nenhum percurso encontrado'), findsOneWidget);
    expect(db.values['percursos']!['teste']!['liberadoOperacao'], false);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'mapa filtra operação e amplia sem simulações ou posições antigas',
    (tester) async {
      final db = _Db();
      final recent = {
        'veiculoId': 'cam05',
        'rotaId': 'LINHA-01',
        'status': 'desvio',
        'latitude': -1.45,
        'longitude': -48.49,
        'ultimaAtualizacao': DateTime.now().toIso8601String(),
      };
      db.values['veiculos_ativos'] = {
        'real': recent,
        'simulado': {...recent, 'simulado': true},
        'antigo': {
          ...recent,
          'status': 'em_rota',
          'ultimaAtualizacao': DateTime.now()
              .subtract(const Duration(minutes: 5))
              .toIso8601String(),
        },
      };
      await _render(tester, const Size(1440, 1080), db: db);
      await tester.scrollUntilVisible(
        find.widgetWithText(ChoiceChip, 'Sem posição recente'),
        250,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.widgetWithText(ChoiceChip, 'Sem posição recente'));
      await tester.pump();
      expect(find.text('Execuções monitoradas • 1'), findsOneWidget);
      final expand = find.text('Ampliar mapa');
      await tester.ensureVisible(expand);
      await tester.tap(expand);
      await tester.pumpAndSettle();
      expect(find.textContaining('1 posição(ões) recente(s)'), findsOneWidget);
      expect(find.text('Mapa operacional ampliado'), findsOneWidget);
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('agenda e matriz filtram escalas reais sem alterar atribuições', (
    tester,
  ) async {
    final db = _Db();
    final today = operationalToday();
    db.values['escalas'] = {
      'today': {
        'linhaNome': 'Linha de hoje',
        'diasSemana': [today.weekday],
        'turno': 'Manhã',
        'status': 'Rascunho',
        'terminalId': 'T1',
      },
      'tomorrow': {
        'linhaNome': 'Linha de amanhã',
        'diasSemana': [today.add(const Duration(days: 1)).weekday],
        'turno': 'Noite',
        'status': 'Rascunho',
        'terminalId': 'T2',
      },
    };
    await _render(tester, const Size(1500, 1200), db: db);
    await tester.tap(find.text('Escalas de coleta').first);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text(calendarDayLabel(today)),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text(calendarDayLabel(today)));
    await tester.pump();
    expect(find.text('1 de 2 escalas'), findsOneWidget);
    await tester.ensureVisible(find.text('Por turno'));
    await tester.tap(find.text('Por turno'));
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('Linha de hoje'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Linha de amanhã'), findsNothing);
    expect(db.values['escalas']!['today']!['status'], 'Rascunho');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('busca rápida do cabeçalho navega sem depender do menu lateral', (
    tester,
  ) async {
    await _render(tester, const Size(1440, 1000));
    await tester.tap(find.byTooltip('Buscar telas'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Buscar telas da plataforma'),
      'motoristas',
    );
    await tester.pump();
    await tester.tap(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.text('Motoristas'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('ID GPS RL: RL-DEMO01'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('prévia dos componentes administrativos com dados fictícios', (
    tester,
  ) async {
    if (!const bool.fromEnvironment('CAPTURE_STITCH')) return;
    await _render(tester, const Size(1440, 1080));
    Future<void> capture(String name) async {
      await tester.pumpAndSettle();
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('admin-preview')),
      );
      final picture = await boundary.toImage();
      await tester.runAsync(() async {
        final bytes = await picture.toByteData(format: ui.ImageByteFormat.png);
        final file = File('build/stitch-preview/$name.png');
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes!.buffer.asUint8List());
      });
      picture.dispose();
    }

    await capture('painel');
    await tester.tap(find.text('Motoristas').first);
    await capture('motoristas');
    await tester.tap(find.text('Escalas de coleta').first);
    await capture('escalas');
    await tester.tap(find.text('Percursos').first);
    await capture('percursos');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
