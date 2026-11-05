// ignore_for_file: subtype_of_sealed_class
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:coleta_gps/services/citizen_experience_store.dart';
import 'package:coleta_gps/screens/citizen_dashboard_screen.dart';
import 'package:coleta_gps/screens/citizen_notices_screen.dart';
import 'package:coleta_gps/screens/citizen_profile_screen.dart';
import 'package:coleta_gps/screens/citizen_feedback_screen.dart';
import 'package:coleta_gps/screens/citizen_welcome_screen.dart';
import 'package:coleta_gps/widgets/citizen_registration_progress.dart';
import 'package:coleta_gps/widgets/citizen_live_map_frame.dart';
import 'package:coleta_gps/features/citizen/data/collection_feedback_repository.dart';
import 'package:coleta_gps/features/registration/presentation/cubit/registration_cubit.dart';
import 'package:coleta_gps/features/registration/presentation/screens/registration_stepper_screen.dart';
import 'package:coleta_gps/services/cep_service.dart';
import 'package:coleta_gps/utils/app_theme.dart';

class _User extends Fake implements User {
  @override
  String get uid => 'resident';
}

class _Auth extends Fake implements FirebaseAuth {
  @override
  User get currentUser => _User();
}

class _Doc extends Fake implements DocumentSnapshot<Map<String, dynamic>> {
  @override
  Map<String, dynamic> data() => {
    'nome': 'Morador Exemplo',
    'email': 'morador@example.com',
    'telefone': '91999999999',
  };
}

// Mutable spy for the SDK reference; production references are never subclassed.
// ignore: must_be_immutable
class _Ref extends Fake implements DocumentReference<Map<String, dynamic>> {
  Map<Object, Object?>? written;
  Source? source;
  @override
  Future<DocumentSnapshot<Map<String, dynamic>>> get([
    GetOptions? options,
  ]) async {
    source = options?.source;
    return _Doc();
  }

  @override
  Future<void> update(Map<Object, Object?> data) async {
    written = Map.of(data);
  }
}

class _Collection extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  _Collection(this.ref);
  final _Ref ref;
  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) {
    expect(path, 'resident');
    return ref;
  }
}

class _Db extends Fake implements FirebaseFirestore {
  final ref = _Ref();
  @override
  CollectionReference<Map<String, dynamic>> collection(String path) {
    expect(path, 'usuarios');
    return _Collection(ref);
  }
}

class _Cep extends CepService {
  final pending = <String, Completer<CepAddress?>>{};
  @override
  Future<CepAddress?> consultarCep(String cep) =>
      (pending[cep] = Completer<CepAddress?>()).future;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    if (!const bool.fromEnvironment('CAPTURE_CITIZEN_STITCH')) return;
    const fontDir =
        'D:/Desenvolvimento/ferramentas/flutter/bin/cache/artifacts/material_fonts';
    for (final entry in {
      'Roboto': 'roboto-regular.ttf',
      'MaterialIcons': 'materialicons-regular.otf',
    }.entries) {
      final loader = FontLoader(entry.key)
        ..addFont(
          File(
            '$fontDir/${entry.value}',
          ).readAsBytes().then(ByteData.sublistView),
        );
      await loader.load();
    }
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
    'avisos persistem sem duplicação, leitura e preferências ficam isoladas por conta',
    () async {
      final store = CitizenExperienceStore();
      await store.bind('A');
      await store.record(
        uid: 'A',
        id: 'session:started',
        stage: 'started',
        line: 'LINHA-01',
      );
      await store.record(
        uid: 'A',
        id: 'session:started',
        stage: 'started',
        line: 'LINHA-01',
      );
      expect(store.notices.length, 1);
      expect(store.unread, 1);
      await store.markRead();
      await store.setNoticeEnabled('started', false);
      await store.bind('B');
      expect(store.notices, isEmpty);
      expect(store.enabled('started'), true);
      await store.record(
        uid: 'A',
        id: 'forbidden',
        stage: 'passed',
        line: 'LINHA-02',
      );
      expect(store.notices, isEmpty);
      await store.bind('A');
      expect(store.notices.length, 1);
      expect(store.unread, 0);
      expect(store.enabled('started'), false);
      await store.bind(null);
      expect(store.notices, isEmpty);
      store.dispose();
    },
  );
  test(
    'histórico limita registros e aparência persiste sem dados de localização',
    () async {
      final store = CitizenExperienceStore();
      await store.bind('A');
      await Future.wait([
        for (var i = 0; i < 105; i++)
          store.record(
            uid: 'A',
            id: 'event$i',
            stage: 'approaching',
            line: 'LINHA-01',
          ),
      ]);
      expect(store.notices.length, 100);
      await store.appearance(theme: ThemeMode.dark, contrast: true, scale: 1.4);
      final other = CitizenExperienceStore();
      await other.bind('A');
      expect(other.notices.length, 100);
      expect(other.mode, ThemeMode.dark);
      expect(other.highContrast, true);
      expect(other.fontScale, 1.4);
      final prefs = await SharedPreferences.getInstance();
      final serialized = prefs.getString('citizen.A.notices')!;
      expect(serialized, isNot(contains('latitude')));
      expect(serialized, isNot(contains('senha')));
      store.dispose();
      other.dispose();
    },
  );
  test(
    'consulta atrasada de CEP não sobrescreve o endereço mais recente',
    () async {
      final cep = _Cep(), cubit = RegistrationCubit(cepService: _Cep());
      await cubit.close();
      final actual = RegistrationCubit(cepService: cep);
      final first = actual.buscarCep('66000001'),
          second = actual.buscarCep('66000002');
      cep.pending['66000002']!.complete(
        const CepAddress(
          cep: '66000002',
          logradouro: 'Rua Nova',
          bairro: 'Marco',
          cidade: 'Belém',
          uf: 'PA',
        ),
      );
      await second;
      cep.pending['66000001']!.complete(
        const CepAddress(
          cep: '66000001',
          logradouro: 'Rua Antiga',
          bairro: 'Marco',
          cidade: 'Belém',
          uf: 'PA',
        ),
      );
      await first;
      expect(actual.state.logradouro, 'Rua Nova');
      await actual.close();
    },
  );
  testWidgets(
    'abas compartilham uma consulta e encerram a assinatura ao sair',
    (tester) async {
      var listens = 0, cancels = 0;
      final source = StreamController<List<Map<String, dynamic>>>.broadcast(
        onListen: () => listens++,
        onCancel: () => cancels++,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: CitizenDashboardScreen(
            nome: 'Morador',
            program: source.stream,
            store: CitizenExperienceStore(),
          ),
        ),
      );
      await tester.pump();
      source.add([
        {
          'linhaNome': 'LINHA-01',
          'diasSemana': [2, 4, 6],
        },
      ]);
      await tester.pumpAndSettle();
      expect(listens, 1);
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Programação'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Dias de coleta do seu ponto'), findsOneWidget);
      expect(cancels, 0);
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Avisos'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Avisos da sua coleta'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(cancels, 1);
      await source.close();
    },
  );
  testWidgets(
    'aviso antigo abre atendimento atual e marca leitura sem liberar mapa',
    (tester) async {
      final store = CitizenExperienceStore();
      await store.bind('A');
      await store.record(
        uid: 'A',
        id: 'old',
        stage: 'approaching',
        line: 'Linha A',
      );
      var opened = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CitizenNoticesScreen(
              store: store,
              onCurrent: () => opened = true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ver atendimento atual'));
      await tester.pumpAndSettle();
      expect(opened, true);
      expect(store.unread, 0);
      expect(find.text('Ver caminhão no mapa'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      store.dispose();
    },
  );
  testWidgets(
    'feedback só confirma após resposta do salvamento e mantém escolha na falha',
    (tester) async {
      var calls = 0;
      final pending = Completer<void>();
      await tester.pumpWidget(
        MaterialApp(
          home: CitizenFeedbackScreen(
            line: 'LINHA-01',
            save: (answer) {
              expect(answer, CollectionFeedbackAnswer.collected);
              calls++;
              return calls == 1
                  ? Future.error(StateError('offline'))
                  : pending.future;
            },
          ),
        ),
      );
      await tester.tap(find.text('Meu lixo foi coletado'));
      await tester.pump();
      await tester.scrollUntilVisible(
        find.text('Enviar resposta'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Enviar resposta'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Sua escolha foi mantida'), findsOneWidget);
      await tester.tap(find.text('Enviar resposta'));
      await tester.pump();
      expect(find.text('Obrigado pelo retorno!'), findsNothing);
      pending.complete();
      await tester.pumpAndSettle();
      expect(find.text('Sua resposta foi registrada.'), findsOneWidget);
    },
  );
  testWidgets(
    'perfil salva somente nome e telefone e consulta confirmação do servidor',
    (tester) async {
      final db = _Db(), store = CitizenExperienceStore();
      await store.bind('resident');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CitizenProfileScreen(
              store: store,
              auth: _Auth(),
              firestore: db,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(db.ref.source, Source.server);
      await tester.ensureVisible(find.text('Editar meus dados'));
      await tester.tap(find.text('Editar meus dados'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Nome completo'),
        'Morador Atualizado',
      );
      await tester.tap(find.text('Salvar alterações'));
      await tester.pumpAndSettle();
      expect(db.ref.written, {
        'nome': 'Morador Atualizado',
        'telefone': '91999999999',
      });
      await tester.pumpWidget(const SizedBox());
      store.dispose();
    },
  );
  testWidgets(
    'cadastro apresenta erro no campo e confirma saída com dados preenchidos',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const RegistrationStepperScreen(),
                  ),
                ),
                child: const Text('Cadastrar'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Cadastrar'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Carlos');
      await tester.scrollUntilVisible(
        find.text('CONTINUAR'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('CONTINUAR'));
      await tester.pumpAndSettle();
      expect(find.text('Informe seu nome e sobrenome.'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Sair do cadastro?'), findsOneWidget);
      await tester.tap(find.text('Continuar cadastro'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        'Carlos',
      );
    },
  );
  for (final dark in [false, true]) {
    testWidgets(
      'perfil, progresso e mapa legíveis em tela pequena, tema $dark e fonte ampliada',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final store = CitizenExperienceStore();
        await store.bind('resident');
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(
              citizen: true,
              brightness: dark ? Brightness.dark : Brightness.light,
            ),
            builder: (c, child) => MediaQuery(
              data: MediaQuery.of(
                c,
              ).copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: Scaffold(
              body: CitizenProfileScreen(
                store: store,
                auth: _Auth(),
                firestore: _Db(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Alto contraste'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(
          MaterialApp(
            builder: (c, child) => MediaQuery(
              data: MediaQuery.of(
                c,
              ).copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: const Scaffold(
              body: SingleChildScrollView(
                child: CitizenRegistrationProgress(step: 3),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: CitizenLiveMapFrame(
                map: const ColoredBox(color: Colors.blue),
                line: 'Uma linha com nome comprido para testar o painel',
                updatedAt: DateTime.now(),
                onPoint: () {},
                onTruck: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        store.dispose();
      },
    );
  }
  testWidgets(
    'boas vindas e conclusão não exibem simulações nem promessas de autenticação externa',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: CitizenWelcomeScreen()));
      expect(find.text('Criar minha conta'), findsOneWidget);
      expect(find.textContaining('gov.br'), findsNothing);
      await tester.pumpWidget(
        MaterialApp(
          home: CitizenRegistrationCompleteScreen(
            name: 'Morador Exemplo',
            openPoint: () {},
          ),
        ),
      );
      expect(find.text('Sua conta foi criada!'), findsOneWidget);
      expect(find.text('Definir ponto no mapa'), findsOneWidget);
    },
  );
  testWidgets('prévias do aplicativo com dados fictícios e componentes reais', (
    tester,
  ) async {
    if (!const bool.fromEnvironment('CAPTURE_CITIZEN_STITCH')) return;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = CitizenExperienceStore();
    await store.bind('resident');
    final scenarios = <String, Widget>{
      'boas-vindas': const CitizenWelcomeScreen(),
      'inicio': CitizenDashboardScreen(
        nome: 'Morador',
        store: store,
        program: Stream.value([
          {
            'linhaNome': 'LINHA-01',
            'diasSemana': [2, 4, 6],
          },
        ]),
      ),
      'cadastro': const RegistrationStepperScreen(),
      'perfil': Scaffold(
        body: CitizenProfileScreen(
          store: store,
          auth: _Auth(),
          firestore: _Db(),
        ),
      ),
      'feedback': CitizenFeedbackScreen(line: 'LINHA-01', save: (_) async {}),
    };
    for (final entry in scenarios.entries) {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(citizen: true),
          home: RepaintBoundary(
            key: const ValueKey('native-preview'),
            child: entry.value,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('native-preview')),
      );
      await tester.runAsync(() async {
        final im = await boundary.toImage(pixelRatio: 2);
        final bytes = await im.toByteData(format: ui.ImageByteFormat.png);
        final file = File('build/citizen-stitch-preview/${entry.key}.png');
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes!.buffer.asUint8List());
        im.dispose();
      });
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(const SizedBox());
    store.dispose();
  });
}
