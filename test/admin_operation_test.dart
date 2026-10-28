import 'package:coleta_gps/services/admin_terminal_service.dart';
import 'package:coleta_gps/services/weekly_reservation_store.dart';
import 'package:coleta_gps/models/weekly_resource_reservation.dart';
import 'package:coleta_gps/screens/admin_course_screen.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:coleta_gps/models/operation_draft.dart';
import 'package:coleta_gps/models/schedule_definition.dart';
import 'package:coleta_gps/services/admin_operation_service.dart';
import 'package:coleta_gps/screens/admin_operation_screen.dart';

class _Db extends Fake implements FirebaseFirestore {
  final documents = <String, Map<String, dynamic>>{};
  int counter = 0;
  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      _Collection(this, path);
  @override
  Future<T> runTransaction<T>(
    TransactionHandler<T> handler, {
    Duration timeout = const Duration(seconds: 30),
    int maxAttempts = 5,
  }) async {
    final tx = _Txn(this);
    final result = await handler(tx);
    for (final write in tx.writes) {
      write();
    }
    return result;
  }
}

// Subtipos restritos ao teste; o aplicativo usa diretamente as classes do SDK.
// ignore: subtype_of_sealed_class
class _Collection extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  _Collection(this.db, this.path);
  final _Db db;
  @override
  final String path;
  @override
  DocumentReference<Map<String, dynamic>> doc([String? id]) =>
      _Ref(db, '$path/${id ?? 'auto${++db.counter}'}');
}

// ignore: subtype_of_sealed_class
class _Ref extends Fake implements DocumentReference<Map<String, dynamic>> {
  _Ref(this.db, this.path);
  final _Db db;
  @override
  final String path;
  @override
  String get id => path.split('/').last;
}

// ignore: subtype_of_sealed_class
class _Snapshot<T> extends Fake implements DocumentSnapshot<T> {
  _Snapshot(this.reference, this.value);
  @override
  final DocumentReference<T> reference;
  final T? value;
  @override
  String get id => reference.id;
  @override
  bool get exists => value != null;
  @override
  T? data() => value;
}

class _Txn extends Fake implements Transaction {
  _Txn(this.db);
  final _Db db;
  final writes = <void Function()>[];
  @override
  Future<DocumentSnapshot<T>> get<T extends Object?>(
    DocumentReference<T> ref,
  ) async {
    if (writes.isNotEmpty) {
      throw StateError('Leitura após escrita.');
    }
    return _Snapshot<T>(ref, db.documents[ref.path] as T?);
  }

  @override
  Transaction set<T>(DocumentReference<T> ref, T data, [SetOptions? options]) {
    writes.add(
      () => db.documents[ref.path] = Map<String, dynamic>.from(data as Map),
    );
    return this;
  }

  @override
  Transaction update(DocumentReference ref, Map<String, dynamic> data) {
    writes.add(
      () => db.documents[ref.path] = {...db.documents[ref.path]!, ...data},
    );
    return this;
  }
}

const driver = OperationOption(
  'driver',
  'Motorista',
  email: 'driver@example.com',
);
const vehicle = OperationOption('truck', 'Caminhão');
const c1 = OperationOption('c1', 'Bairro 1', operational: true);
const c2 = OperationOption('c2', 'Bairro 2', operational: true);
OperationDraft draft({List<OperationOption>? courses, List<int>? days}) =>
    OperationDraft(
      driver: driver,
      vehicle: vehicle,
      courses: courses ?? [c1, c2],
      days: days ?? [2, 4, 6],
      shift: 'Manhã',
    );
_Db _fixture() {
  final db = _Db();
  db.documents.addAll({
    'usuarios/driver': {'tipo': 'motorista', 'email': 'driver@example.com'},
    'veiculos/truck': {'nome': 'Caminhão', 'ativo': true},
    for (final course in [c1, c2])
      'percursos/${course.id}': {
        'bairro': course.name,
        'liberadoOperacao': true,
        'tempoEstimado': '1h',
        'pontos': [
          {'latitude': -1.45, 'longitude': -48.49},
          {'latitude': -1.451, 'longitude': -48.49},
        ],
      },
  });
  return db;
}

void main() {
  lineAssignmentTests();
  terminalBindingTests();
  test(
    'editar rascunho preserva atribuição e auditória acompanha ativação',
    () async {
      final db = _fixture();
      final service = AdminOperationService(firestore: db, actorUid: 'admin');
      final id = await service.saveDraft(draft());
      await service.saveDraft(draft(days: [1, 3, 5]), id: id);
      expect(db.documents['escalas/$id']!['diasSemana'], [1, 3, 5]);
      expect(
        db.documents['usuarios/driver']!.containsKey('escalaAtualId'),
        isFalse,
      );
      await service.activate(id);
      expect(
        db.documents.entries
            .where((e) => e.key.startsWith('auditoria_administrativa/'))
            .single
            .value['acao'],
        'atribuir',
      );
      await expectLater(service.saveDraft(draft(), id: id), throwsStateError);
    },
  );
  test(
    'motorista ou percurso arquivado impede ativação sem mudar escala',
    () async {
      for (final path in ['usuarios/driver', 'percursos/course1']) {
        final db = _fixture();
        final service = AdminOperationService(firestore: db, actorUid: 'admin');
        final id = await service.saveDraft(draft());
        final coursePath = db.documents.keys.firstWhere(
          (k) => k.startsWith('percursos/'),
        );
        db.documents[path == 'usuarios/driver'
                ? path
                : coursePath]!['arquivado'] =
            true;
        await expectLater(service.activate(id), throwsStateError);
        expect(db.documents['escalas/$id']!['status'], 'Rascunho');
      }
    },
  );

  test(
    'correção da reserva usa a escala existente e cancela somente a reserva conflitante',
    () async {
      final db = _fixture();
      db.documents['escalas/desired'] = {
        ...draft().toMap('desired'),
        'status': 'Ativa',
      };
      db.documents['usuarios/driver']!['fonteEscalas'] = 'uid';
      db.documents['usuarios/driver']!['escalaAtualId'] = 'desired';
      db.documents['escalas/other'] = {
        ...draft().toMap('other'),
        'motoristaUid': 'otherDriver',
        'status': 'Ativa',
      };
      db.documents['veiculos/truck']!['escalaAtualId'] = 'other';
      db.documents['rotas/other_etapa_1'] = {
        'escalaId': 'other',
        'motoristaUid': 'otherDriver',
        'status': 'Ativa',
      };
      db.documents['historico_rotas/existing'] = {'status': 'Concluída'};
      await AdminOperationService(
        firestore: db,
        actorUid: 'admin',
      ).reconcileVehicle('desired');
      expect(db.documents['veiculos/truck']!['escalaAtualId'], 'desired');
      expect(db.documents['escalas/other']!['status'], 'Cancelada');
      expect(db.documents['rotas/other_etapa_1']!['status'], 'Cancelada');
      expect(db.documents['escalas/desired']!['status'], 'Ativa');
      expect(db.documents['historico_rotas/existing']!['status'], 'Concluída');
    },
  );
  test('correção bloqueia veículo em coleta sem alterar reservas', () async {
    final db = _fixture();
    db.documents['escalas/desired'] = {
      ...draft().toMap('desired'),
      'status': 'Ativa',
    };
    db.documents['usuarios/driver']!.addAll({
      'fonteEscalas': 'uid',
      'escalaAtualId': 'desired',
    });
    db.documents['veiculos/truck']!['escalaAtualId'] = 'other';
    db.documents['veiculos_ativos/Caminhão'] = {'status': 'coletando'};
    await expectLater(
      AdminOperationService(
        firestore: db,
        actorUid: 'admin',
      ).reconcileVehicle('desired'),
      throwsStateError,
    );
    expect(db.documents['veiculos/truck']!['escalaAtualId'], 'other');
  });

  test(
    'rascunho congela sequência e calendário e não representa escala ativa',
    () {
      final courses = [c2, c1], days = [6, 2, 4];
      final d = draft(courses: courses, days: days);
      courses.clear();
      days.clear();
      final map = d.toMap('s1');
      expect(map['percursosIds'], ['c2', 'c1']);
      expect(map['diasSemana'], [2, 4, 6]);
      final scale = ScheduleDefinition.fromMap('s1', map);
      expect(scale.status, 'Rascunho');
      expect(() => draft(days: []), throwsFormatException);
      expect(() => draft(courses: [c1, c1]), throwsFormatException);
    },
  );
  test('salvar rascunho preserva perfil, veículo e escala atual', () async {
    final db = _fixture();
    db.documents['usuarios/driver']!['escalaAtualId'] = 'old';
    final id = await AdminOperationService(
      firestore: db,
      actorUid: 'admin',
    ).saveDraft(draft());
    expect(db.documents['escalas/$id']!['status'], 'Rascunho');
    expect(db.documents['escalas/$id']!['bairrosSequencia'], [
      'Bairro 1',
      'Bairro 2',
    ]);
    expect(db.documents['usuarios/driver']!['escalaAtualId'], 'old');
    expect(db.documents.keys.where((k) => k.startsWith('rotas/')), isEmpty);
  });
  test(
    'ativação cria rotas ordenadas e vincula perfil e veículo juntos',
    () async {
      final db = _fixture();
      final service = AdminOperationService(firestore: db, actorUid: 'admin');
      final id = await service.saveDraft(draft());
      await service.activate(id);
      expect(db.documents['usuarios/driver']!['fonteEscalas'], 'uid');
      expect(db.documents['usuarios/driver']!['escalaAtualId'], id);
      expect(db.documents['veiculos/truck']!['escalaAtualId'], id);
      expect(db.documents['escalas/$id']!['status'], 'Ativa');
      expect(db.documents['rotas/${id}_etapa_1']!['bairro'], 'Bairro 1');
      expect(db.documents['rotas/${id}_etapa_2']!['ordemEtapa'], 2);
    },
  );
  test(
    'veículo ocupado ou percurso sem liberação preserva rascunho e perfil',
    () async {
      for (final failure in [
        'tracking',
        'course',
        'reserved',
        'driver',
        'vehicle',
      ]) {
        final db = _fixture();
        final service = AdminOperationService(firestore: db, actorUid: 'admin');
        final id = await service.saveDraft(draft());
        switch (failure) {
          case 'tracking':
            db.documents['veiculos_ativos/Caminhão'] = {'status': 'em_rota'};
          case 'course':
            db.documents['percursos/c1']!['liberadoOperacao'] = false;
          case 'reserved':
            db.documents['veiculos/truck']!['escalaAtualId'] = 'foreign';
            db.documents['escalas/foreign'] = {'status': 'Ativa'};
          case 'driver':
            db.documents['usuarios/driver']!['tipo'] = 'cidadao';
          case 'vehicle':
            db.documents['veiculos/truck']!['ativo'] = false;
        }
        await expectLater(service.activate(id), throwsStateError);
        expect(db.documents['escalas/$id']!['status'], 'Rascunho');
        expect(db.documents['usuarios/driver']!['fonteEscalas'], isNull);
        expect(db.documents.keys.where((k) => k.startsWith('rotas/')), isEmpty);
      }
    },
  );
  test(
    'reposição cancela somente escala anterior do titular e bloqueia veículo anterior em uso',
    () async {
      final db = _fixture();
      final service = AdminOperationService(firestore: db, actorUid: 'admin');
      db.documents['usuarios/driver']!['escalaAtualId'] = 'old';
      db.documents['escalas/old'] = {
        'motoristaUid': 'driver',
        'veiculoId': 'oldtruck',
        'status': 'Ativa',
      };
      db.documents['veiculos/oldtruck'] = {
        'nome': 'Anterior',
        'ativo': true,
        'escalaAtualId': 'old',
      };
      final id = await service.saveDraft(draft());
      db.documents['veiculos_ativos/Anterior'] = {'status': 'em_rota'};
      await expectLater(service.activate(id), throwsStateError);
      expect(db.documents['escalas/old']!['status'], 'Ativa');
      db.documents.remove('veiculos_ativos/Anterior');
      await service.activate(id);
      expect(db.documents['escalas/old']!['status'], 'Cancelada');
      expect(db.documents['usuarios/driver']!['escalaAtualId'], id);
    },
  );
  testWidgets(
    'formulário exige escolhas e envia rascunho com sequência escolhida',
    (tester) async {
      OperationDraft? saved;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OperationDraftForm(
              catalog: const OperationCatalog(
                drivers: [driver],
                vehicles: [vehicle],
                courses: [c1, c2],
              ),
              save: (d) async {
                saved = d;
                return 's1';
              },
            ),
          ),
        ),
      );
      await tester.tap(find.text('Disponível para reivindicação'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Atribuir uma linha do terminal'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Salvar rascunho'));
      await tester.pumpAndSettle();
      expect(saved, isNull);
      expect(find.text('Escolha motorista e veículo.'), findsOneWidget);
      for (final label in ['Motorista', 'Veículo ativo', 'Percurso']) {
        final field = find.byWidgetPredicate(
          (w) =>
              w is DropdownButtonFormField<OperationOption> &&
              w.decoration.labelText == label,
        );
        await tester.ensureVisible(field);
        await tester.tap(field);
        await tester.pumpAndSettle();
        await tester.tap(
          find
              .text(
                label == 'Motorista'
                    ? 'Motorista • driver@example.com'
                    : label == 'Veículo ativo'
                    ? 'Caminhão'
                    : 'Bairro 1',
              )
              .last,
        );
        await tester.pumpAndSettle();
      }
      await tester.ensureVisible(find.text('Adicionar à sequência'));
      await tester.tap(find.text('Adicionar à sequência'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Terça'));
      await tester.tap(find.text('Terça'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Salvar rascunho'));
      await tester.pumpAndSettle();
      expect(saved?.driver?.id, 'driver');
      expect(saved?.courses.single.id, 'c1');
      expect(saved?.days, [2]);
    },
  );
  test(
    'liberação salva só o percurso conferido; mudança concorrente é rejeitada',
    () async {
      final db = _fixture();
      final service = AdminOperationService(firestore: db, actorUid: 'admin');
      db.documents['percursos/c1']!['liberadoOperacao'] = false;
      final expected = NeighborhoodCourse.fromMap(
        'c1',
        db.documents['percursos/c1']!,
      );
      db.documents['percursos/c1']!['bairro'] = 'Mudou';
      await expectLater(
        service.releaseCourse('c1', expected),
        throwsStateError,
      );
      expect(db.documents['percursos/c1']!['liberadoOperacao'], false);
      db.documents['percursos/c1']!['bairro'] = 'Bairro 1';
      await service.releaseCourse('c1', expected);
      expect(db.documents['percursos/c1']!['liberadoOperacao'], true);
      expect(db.documents['usuarios/driver']!['fonteEscalas'], isNull);
    },
  );
  testWidgets('liberação visual exige confirmação humana antes de salvar', (
    tester,
  ) async {
    var releases = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CourseReviewDialog(
            'c1',
            _fixture().documents['percursos/c1']!,
            confirmRelease: () async => true,
            onRelease: (id, course) async {
              releases++;
            },
          ),
        ),
      ),
    );
    final button = find.widgetWithText(FilledButton, 'Liberar para escala');
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(releases, 1);
  });
}

void lineAssignmentTests() {
  _Db fixture() {
    final db = _fixture();
    db.documents['terminais/TERMINAL-01'] = {'ativo': true};
    db.documents['linhas/TERMINAL-01:L1'] = {
      'ativo': true,
      'terminalId': 'TERMINAL-01',
      'percursosIds': ['c1', 'c2'],
    };
    db.documents['usuarios/driver']!['terminalId'] = 'TERMINAL-01';
    db.documents['veiculos/truck']!['terminalId'] = 'TERMINAL-01';
    return db;
  }

  OperationDraft lineDraft() => OperationDraft(
    driver: driver,
    vehicle: vehicle,
    courses: [c1, c2],
    days: [2, 4, 6],
    shift: 'Manhã',
    terminalId: 'TERMINAL-01',
    lineId: 'TERMINAL-01:L1',
  );
  test('linha salva terminal e sequência mas não ativa sem regras', () async {
    final db = fixture();
    final service = AdminOperationService(firestore: db, actorUid: 'admin');
    final id = await service.saveDraft(lineDraft());
    expect(db.documents['escalas/$id']!['linhaId'], 'TERMINAL-01:L1');
    await expectLater(service.activate(id), throwsStateError);
    expect(db.documents['escalas/$id']!['status'], 'Rascunho');
    expect(
      db.documents.keys.any((k) => k.startsWith('reservas_semanais/')),
      false,
    );
  });
  test(
    'linha diferente do terminal ou com sequência alterada rejeitada',
    () async {
      final db = fixture();
      db.documents['linhas/TERMINAL-01:L1']!['percursosIds'] = ['c2', 'c1'];
      final service = AdminOperationService(firestore: db, actorUid: 'admin');
      await expectLater(service.saveDraft(lineDraft()), throwsStateError);
      expect(db.documents.keys.any((k) => k.startsWith('escalas/')), false);
    },
  );
  test(
    'ativação reserva três recursos e materializa rotas atomicamente',
    () async {
      final db = fixture();
      db.documents['configuracao_administrativa/reservas_semanais'] = {
        'versao': 1,
      };
      final service = AdminOperationService(firestore: db, actorUid: 'admin');
      final id = await service.saveDraft(lineDraft());
      await service.activate(id);
      final reservations = db.documents.entries.where(
        (e) => e.key.startsWith('reservas_semanais/'),
      );
      expect(reservations.length, 3);
      for (final entry in reservations) {
        expect(entry.value['ocupacoes'], {
          '2_manha': id,
          '4_manha': id,
          '6_manha': id,
        });
      }
      expect(db.documents['escalas/$id']!['status'], 'Ativa');
      expect(db.documents['usuarios/driver']!['escalaAtualId'], id);
    },
  );
  test(
    'conflito de linha não cria reservas parciais nem troca motorista',
    () async {
      final db = fixture();
      db.documents['configuracao_administrativa/reservas_semanais'] = {
        'versao': 1,
      };
      db.documents['reservas_semanais/linha_TERMINAL-01:L1'] = {
        'tipoRecurso': 'linha',
        'recursoId': 'TERMINAL-01:L1',
        'ocupacoes': {'4_manha': 'other'},
      };
      final service = AdminOperationService(firestore: db, actorUid: 'admin');
      final id = await service.saveDraft(lineDraft());
      await expectLater(service.activate(id), throwsStateError);
      expect(db.documents['escalas/$id']!['status'], 'Rascunho');
      expect(
        db.documents.containsKey('reservas_semanais/motorista_driver'),
        false,
      );
      expect(
        db.documents['usuarios/driver']!.containsKey('escalaAtualId'),
        false,
      );
    },
  );
  test('liberação conserva reservas de outras escalas e dias', () async {
    final db = fixture();
    final request = WeeklyResourceReservation(
      terminalId: 'TERMINAL-01',
      scheduleId: 'mine',
      driverId: 'driver',
      vehicleId: 'truck',
      lineId: 'TERMINAL-01:L1',
      days: [2, 4],
      shift: 'Manhã',
    );
    db.documents['reservas_semanais/motorista_driver'] = {
      'tipoRecurso': 'motorista',
      'recursoId': 'driver',
      'ocupacoes': {'2_manha': 'mine', '4_manha': 'other', '6_manha': 'mine'},
    };
    final store = WeeklyReservationStore(db);
    await db.runTransaction((tx) async {
      final prepared = await store.prepare(tx, request, release: true);
      store.write(tx, prepared);
    });
    expect(db.documents['reservas_semanais/motorista_driver']!['ocupacoes'], {
      '4_manha': 'other',
      '6_manha': 'mine',
    });
  });
}

void terminalBindingTests() {
  _Db fixture() {
    final db = _fixture();
    db.documents['terminais/TERMINAL-01'] = {'ativo': true};
    db.documents['usuarios/driver']!['escalaAtualId'] = 'current';
    db.documents['veiculos/truck']!['escalaAtualId'] = 'current';
    db.documents['escalas/current'] = {
      'motoristaUid': 'driver',
      'veiculoId': 'truck',
      'status': 'Ativa',
      'diasSemana': [2, 4, 6],
      'turno': 'Manhã',
      'percursosIds': ['c1'],
    };
    return db;
  }

  Future<void> bind(_Db db) =>
      AdminTerminalService(firestore: db, actorUid: 'admin').bindResources(
        terminalId: 'TERMINAL-01',
        driverId: 'driver',
        vehicleId: 'truck',
      );
  test('vínculo mantém escala, calendário e motorista com auditoria', () async {
    final db = fixture();
    final previous = Map<String, dynamic>.from(
      db.documents['escalas/current']!,
    );
    await bind(db);
    expect(db.documents['usuarios/driver']!['terminalId'], 'TERMINAL-01');
    expect(db.documents['veiculos/truck']!['terminalId'], 'TERMINAL-01');
    expect(db.documents['escalas/current'], previous);
    expect(db.documents['usuarios/driver']!['escalaAtualId'], 'current');
    expect(
      db.documents.entries
          .where((e) => e.key.startsWith('auditoria_administrativa/'))
          .length,
      2,
    );
  });
  test(
    'cadastro de outro terminal não pode ser transferido silenciosamente',
    () async {
      final db = fixture();
      db.documents['usuarios/driver']!['terminalId'] = 'TERMINAL-02';
      await expectLater(bind(db), throwsStateError);
      expect(db.documents['veiculos/truck']!.containsKey('terminalId'), false);
    },
  );
  test('atribuições diferentes bloqueiam vínculo', () async {
    final db = fixture();
    db.documents['veiculos/truck']!['escalaAtualId'] = 'other';
    await expectLater(bind(db), throwsStateError);
    expect(db.documents['usuarios/driver']!.containsKey('terminalId'), false);
  });
  test('coleta em andamento bloqueia vínculo e preserva cadastros', () async {
    final db = fixture();
    db.documents['veiculos_ativos/Caminhão'] = {'status': 'em_andamento'};
    await expectLater(bind(db), throwsStateError);
    expect(db.documents['usuarios/driver']!.containsKey('terminalId'), false);
  });
}
