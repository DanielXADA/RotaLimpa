// ignore_for_file: subtype_of_sealed_class
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:coleta_gps/core/platform/admin_report_download.dart';
import 'package:coleta_gps/models/admin_insights.dart';
import 'package:coleta_gps/models/admin_operational_report.dart';
import 'package:coleta_gps/screens/admin_operational_reports_screen.dart';
import 'package:coleta_gps/screens/admin_recorded_trip_screen.dart';
import 'package:coleta_gps/services/admin_operational_report_service.dart';
import 'package:coleta_gps/utils/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Download implements AdminReportDownload {
  String? filename, contents;
  @override
  bool get supported => true;
  @override
  void saveCsv(String name, String csv) {
    filename = name;
    contents = csv;
  }
}

class _Doc extends Fake implements QueryDocumentSnapshot<Map<String, dynamic>> {
  _Doc(this.id);
  @override
  final String id;
  @override
  Map<String, dynamic> data() => {'rotaId': id};
}

class _Snapshot extends Fake implements QuerySnapshot<Map<String, dynamic>> {
  @override
  List<QueryDocumentSnapshot<Map<String, dynamic>>> get docs =>
      List.generate(31, (i) => _Doc('route-$i'));
}

class _Db extends Fake implements FirebaseFirestore {
  final calls = <Object?>[];
  @override
  CollectionReference<Map<String, dynamic>> collection(String path) {
    calls.add(path);
    return _Query(calls);
  }
}

class _Query extends Fake implements CollectionReference<Map<String, dynamic>> {
  _Query(this.calls);
  final List<Object?> calls;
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
  }) {
    calls.add([field, isGreaterThanOrEqualTo, isLessThan]);
    return this;
  }

  @override
  Query<Map<String, dynamic>> orderBy(Object field, {bool descending = false}) {
    calls.add([field, descending]);
    return this;
  }

  @override
  Query<Map<String, dynamic>> limit(int limit) {
    calls.add(limit);
    return this;
  }

  @override
  Query<Map<String, dynamic>> startAfterDocument(DocumentSnapshot doc) {
    calls.add(doc);
    return this;
  }

  @override
  Future<QuerySnapshot<Map<String, dynamic>>> get([GetOptions? options]) async {
    calls.add(options?.source);
    return _Snapshot();
  }
}

void main() {
  setUpAll(() async {
    if (!const bool.fromEnvironment('CAPTURE_URBAN')) return;
    const dir =
        'D:/Desenvolvimento/ferramentas/flutter/bin/cache/artifacts/material_fonts';
    for (final entry in {
      'Roboto': 'roboto-regular.ttf',
      'MaterialIcons': 'materialicons-regular.otf',
    }.entries) {
      final loader = FontLoader(entry.key)
        ..addFont(
          File('$dir/${entry.value}').readAsBytes().then(ByteData.sublistView),
        );
      await loader.load();
    }
  });
  testWidgets(
    'revisão do trajeto usa amostras reais, preserva lacunas e fonte ampliada',
    (tester) async {
      final points = recordedTripPoints([
        {
          'latitude': -1.45,
          'longitude': -48.49,
          'timestamp': '2026-11-03T10:00:00Z',
        },
        {'latitude': -1.451, 'longitude': -48.491},
        {'latitude': double.nan, 'longitude': -48.49},
        {'latitude': -1.452, 'longitude': -48.492},
      ]);
      expect(points.length, 4);
      expect(points[2], isNull);
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var lineCount = 0, markerCount = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(administrative: true),
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(
              c,
            ).copyWith(textScaler: const TextScaler.linear(1.8)),
            child: child!,
          ),
          home: AdminRecordedTripScreen(
            points: points,
            routeId: 'LINHA-01',
            mapBuilder: (markers, lines) {
              lineCount = lines.length;
              markerCount = markers.length;
              return const ColoredBox(color: Colors.blue);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      final slider = find.byType(Slider);
      await tester.ensureVisible(slider);
      tester.widget<Slider>(slider).onChanged!(1);
      await tester.pump();
      expect(lineCount, 1);
      expect(markerCount, 1);
      tester.widget<Slider>(slider).onChanged!(2);
      await tester.pump();
      expect(lineCount, 1);
      expect(markerCount, 0);
      tester.widget<Slider>(slider).onChanged!(3);
      await tester.pump();
      expect(lineCount, 1);
      expect(markerCount, 1);
      expect(tester.takeException(), isNull);
    },
  );
  final recorded = DateTime.utc(2026, 11, 3, 2, 10);
  final feedbackRows = [
    AdminRecord('private-resident-session', {
      'rotaId': 'LINHA-A',
      'resposta': 'coletado',
      'registradoEm': Timestamp.fromDate(recorded),
      'moradorUid': 'private-resident',
      'latitude': -1.45,
    }),
    AdminRecord('other', {
      'rotaId': 'LINHA-B',
      'resposta': 'perdeu',
      'registradoEm': Timestamp.fromDate(recorded),
    }),
  ];
  test(
    'datas usam Belém, duração inválida não vira sucesso e CSV neutraliza fórmulas',
    () {
      expect(reportDate(recorded), '02/11/2026 23:10');
      expect(
        reportDate(reportTimestamp('2026-11-03T07:15:00')),
        '03/11/2026 07:15',
      );
      expect(
        reportDate(reportTimestamp('2026-11-03T07:15:00-03:00')),
        '03/11/2026 07:15',
      );
      expect(
        executionDuration(
          const AdminRecord('bad', {
            'inicio': '2026-11-03T12:00:00Z',
            'fim': '2026-11-03T10:00:00Z',
          }),
        ),
        isNull,
      );
      expect(
        durationLabel(
          executionDuration(
            const AdminRecord('ok', {
              'inicio': '2026-11-03T10:00:00Z',
              'fim': '2026-11-03T11:32:59Z',
            }),
          ),
        ),
        '1h 32min',
      );
      final csv = operationalCsv([
        ['=HYPERLINK("x")', ' +1', '@SUM', '-1', 'a;"b\nc'],
      ]);
      expect(csv.startsWith('\uFEFF'), isTrue);
      expect(csv, contains("'="));
      expect(csv, contains("' +1"));
      expect(csv, contains("'@SUM"));
      expect(csv, contains("'-1"));
      expect(csv, contains('a;""b\nc'));
    },
  );
  test(
    'filtro cruza percurso e resposta, exportação omite identidade e localização',
    () {
      final rows = filterReportRows(
        feedbackRows,
        query: 'linha-b',
        kind: AdminReportKind.feedback,
        answer: 'perdeu',
      );
      expect(rows.map((r) => r.id), ['other']);
      expect(
        filterReportRows(
          feedbackRows,
          query: 'linha-a',
          kind: AdminReportKind.feedback,
          answer: 'perdeu',
        ),
        isEmpty,
      );
      final csv = exportOperationalReport(
        AdminReportKind.feedback,
        feedbackRows,
      );
      expect(csv, contains('Lixo coletado'));
      expect(csv, isNot(contains('private-resident')));
      expect(csv, isNot(contains('-1.45')));
    },
  );
  test(
    'consulta limitada usa servidor, intervalo exclusivo e cursor de documento',
    () async {
      for (final kind in AdminReportKind.values) {
        final db = _Db(), after = _Doc('cursor');
        final request = OperationalReportRequest(
          kind: kind,
          from: recorded,
          until: recorded.add(const Duration(days: 7)),
          after: after,
        );
        final page = await AdminOperationalReportService(
          firestore: db,
        ).load(request);
        expect(page.rows.length, 30);
        expect(page.next?.id, 'route-29');
        expect(
          db.calls,
          containsAllInOrder([
            kind.collection,
            [kind.dateField, Timestamp.fromDate(request.from), null],
            [kind.dateField, null, Timestamp.fromDate(request.until)],
            [kind.dateField, true],
            31,
            after,
            Source.server,
          ]),
        );
        await expectLater(
          AdminOperationalReportService(firestore: db).load(
            OperationalReportRequest(
              kind: kind,
              from: recorded,
              until: recorded.add(const Duration(days: 94)),
            ),
          ),
          throwsArgumentError,
        );
      }
    },
  );

  Future<void> render(
    WidgetTester tester, {
    required AdminReportKind kind,
    required Future<OperationalReportPage> Function(OperationalReportRequest)
    load,
    _Download? download,
    Size size = const Size(1400, 1200),
    double scale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(administrative: true),
        builder: (c, child) => MediaQuery(
          data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: RepaintBoundary(
              key: const ValueKey('report-preview'),
              child: ColoredBox(
                color: const Color(0xFFF3F6FA),
                child: AdminOperationalReportsScreen(
                  kind: kind,
                  now: recorded,
                  load: load,
                  download: download,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('respostas filtradas exportam somente a página exibida', (
    tester,
  ) async {
    final download = _Download();
    await render(
      tester,
      kind: AdminReportKind.feedback,
      download: download,
      load: (_) async => OperationalReportPage(feedbackRows),
    );
    await tester.enterText(find.byType(TextField), 'LINHA-B');
    await tester.pump();
    final export = find.text('Exportar esta página (CSV)');
    await tester.ensureVisible(export);
    await tester.tap(export);
    await tester.pump();
    expect(download.contents, contains('LINHA-B'));
    expect(download.contents, isNot(contains('LINHA-A')));
    expect(tester.takeException(), isNull);
  });
  testWidgets('prévia visual dos relatórios com registros fictícios', (
    tester,
  ) async {
    if (!const bool.fromEnvironment('CAPTURE_URBAN')) return;
    for (final kind in AdminReportKind.values) {
      await render(
        tester,
        kind: kind,
        download: _Download(),
        size: const Size(1280, 1150),
        load: (_) async => OperationalReportPage(
          kind == AdminReportKind.feedback
              ? feedbackRows
              : [
                  AdminRecord('recibo-demonstracao', {
                    'rotaId': 'Canudos • LINHA-01',
                    'veiculoId': 'Caminhão 01',
                    'criadoEm': Timestamp.fromDate(recorded),
                    'inicio': '2026-11-02T19:10:00-03:00',
                    'fim': '2026-11-02T22:05:00-03:00',
                    'totalPontos': 125,
                  }),
                ],
        ),
      );
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('report-preview')),
      );
      await tester.runAsync(() async {
        final image = await boundary.toImage();
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        final file = File('build/urban-preview/${kind.name}.png');
        await file.parent.create(recursive: true);
        await file.writeAsBytes(data!.buffer.asUint8List());
        image.dispose();
      });
    }
  });
  testWidgets(
    'trocar tipo da consulta descarta registros e filtros anteriores',
    (tester) async {
      await render(
        tester,
        kind: AdminReportKind.executions,
        load: (_) async => const OperationalReportPage([
          AdminRecord('receipt', {
            'rotaId': 'Recibo antigo',
            'veiculoId': 'C1',
          }),
        ]),
      );
      await tester.enterText(find.byType(TextField), 'antigo');
      await render(
        tester,
        kind: AdminReportKind.feedback,
        load: (_) async => OperationalReportPage(feedbackRows),
      );
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      expect(find.text('Recibo antigo'), findsNothing);
      await tester.scrollUntilVisible(
        find.textContaining('LINHA-B'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('LINHA-B'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'paginação mantém cursor e erro não reaproveita números antigos',
    (tester) async {
      final requests = <OperationalReportRequest>[];
      final pending = Completer<OperationalReportPage>();
      await render(
        tester,
        kind: AdminReportKind.executions,
        load: (r) {
          requests.add(r);
          return requests.length == 1
              ? Future.value(
                  OperationalReportPage([
                    const AdminRecord('receipt', {
                      'rotaId': 'Rota confirmada',
                      'veiculoId': 'C1',
                    }),
                  ], next: _Doc('next')),
                )
              : pending.future;
        },
      );
      await tester.ensureVisible(find.text('Próxima'));
      await tester.tap(find.text('Próxima'));
      await tester.pump();
      expect(requests.last.after?.id, 'next');
      expect(find.text('ENCERRAMENTOS'), findsNothing);
      pending.completeError(StateError('offline'));
      await tester.pumpAndSettle();
      expect(find.text('Consulta indisponível'), findsOneWidget);
      expect(find.text('Rota confirmada'), findsNothing);
    },
  );
  testWidgets('relatório compacto e fonte ampliada continuam operáveis', (
    tester,
  ) async {
    await render(
      tester,
      kind: AdminReportKind.feedback,
      size: const Size(360, 640),
      scale: 1.8,
      load: (_) async => OperationalReportPage(feedbackRows),
    );
    await tester.scrollUntilVisible(
      find.text('Próxima'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull);
  });
}
