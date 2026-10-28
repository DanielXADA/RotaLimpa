// SDK sealed subtypes are restricted to these isolated widget-test doubles.
// ignore_for_file: subtype_of_sealed_class
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:coleta_gps/screens/admin_workspace_screen.dart';
import 'package:coleta_gps/core/platform/admin_platform_capabilities.dart';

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

Future<void> render(
  WidgetTester tester,
  Size size, {
  AdminPlatformCapabilities? platform,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      home: AdminWorkspaceScreen(
        firestore: _Db(),
        auth: _Auth(),
        platformCapabilities: platform,
        mapBuilder: (_) => const ColoredBox(
          color: Color(0xffdbeafe),
          child: Center(child: Text('Mapa isolado para teste')),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 200));
}

void main() {
  testWidgets(
    'painel desktop navega para motoristas e filtra sem listar moradores',
    (tester) async {
      await render(tester, const Size(1440, 1000));
      expect(tester.takeException(), isNull);
      expect(find.text('Veículos ativos'), findsOneWidget);
      await tester.tap(find.text('Motoristas').first);
      await tester.pump();
      expect(find.text('Motorista São Brás'), findsOneWidget);
      expect(find.text('Cidadão não listado'), findsNothing);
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
    await render(tester, const Size(400, 850));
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
    await render(tester, const Size(1440, 1000), platform: platform);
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
}
