import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:coleta_gps/features/citizen/data/public_collection_feed.dart';
import 'package:coleta_gps/features/citizen/data/public_collection_sample.dart';

class _Metadata extends Fake implements SnapshotMetadata {
  _Metadata({this.isFromCache = false, this.hasPendingWrites = false});
  @override
  final bool isFromCache;
  @override
  final bool hasPendingWrites;
}

// Fake restrito ao teste; o aplicativo não implementa classes seladas do SDK.
// ignore: subtype_of_sealed_class
class _Snapshot extends Fake implements DocumentSnapshot<Map<String, dynamic>> {
  _Snapshot(this.value, {bool cached = false, bool pending = false})
    : metadata = _Metadata(isFromCache: cached, hasPendingWrites: pending);
  final Map<String, dynamic>? value;
  @override
  final SnapshotMetadata metadata;
  @override
  bool get exists => value != null;
  @override
  Map<String, dynamic>? data() => value;
}

void main() {
  final start = DateTime.utc(2026, 10, 5, 15);
  Map<String, dynamic> payload() => {
    'municipioId': 1501402,
    'sessaoId': 's1',
    'passagemId': 'p1',
    'ruaId': 'street1',
    'revisao': 'v1',
    'latitude': -1.45,
    'longitude': -48.498,
    'precisao': 3,
    'observadoEm': Timestamp.fromDate(start),
    'atualizadoEm': Timestamp.fromDate(start),
    'status': 'coletando',
    'publicado': true,
  };
  testWidgets(
    'leitura ignora cache e gravação pendente; expira sem novo snapshot',
    (tester) async {
      var clock = start;
      var cancelled = false;
      final source = StreamController<DocumentSnapshot<Map<String, dynamic>>>(
        onCancel: () => cancelled = true,
      );
      final values = <PublicCollectionSample?>[];
      final feed = PublicCollectionFeed(
        snapshots: (id) {
          expect(id, 'public-id');
          return source.stream;
        },
        now: () => clock,
      );
      final listener = feed.watch('public-id').listen(values.add);
      source.add(_Snapshot(payload(), cached: true));
      await tester.pump();
      expect(values.last, isNull);
      source.add(_Snapshot(payload(), pending: true));
      await tester.pump();
      expect(values.last, isNull);
      source.add(_Snapshot(payload()));
      await tester.pump();
      expect(values.last, isNotNull);
      clock = start.add(const Duration(seconds: 31));
      await tester.pump(const Duration(seconds: 1));
      expect(values.last, isNull);
      await tester.runAsync(() async {
        await listener.cancel();
      });
      expect(cancelled, true);
      await tester.runAsync(() async {
        await source.close();
      });
    },
  );
  testWidgets(
    'snapshot com pequena diferença de relógio aguarda e se torna disponível',
    (tester) async {
      var clock = start;
      final source = StreamController<DocumentSnapshot<Map<String, dynamic>>>();
      final values = <PublicCollectionSample?>[];
      final listener = PublicCollectionFeed(
        snapshots: (_) => source.stream,
        now: () => clock,
      ).watch('public-id').listen(values.add);
      source.add(
        _Snapshot({
          ...payload(),
          'observadoEm': Timestamp.fromDate(
            start.add(const Duration(milliseconds: 17)),
          ),
        }),
      );
      await tester.pump();
      expect(values.last, isNull);
      clock = start.add(const Duration(milliseconds: 20));
      await tester.pump(const Duration(seconds: 1));
      expect(values.last, isNotNull);
      await tester.runAsync(() async {
        await listener.cancel();
        await source.close();
      });
    },
  );
  testWidgets(
    'espera de relógio preserva a amostra válida da mesma ocorrência',
    (tester) async {
      var clock = start;
      final source = StreamController<DocumentSnapshot<Map<String, dynamic>>>();
      final values = <PublicCollectionSample?>[];
      final listener = PublicCollectionFeed(
        snapshots: (_) => source.stream,
        now: () => clock,
      ).watch('public-id').listen(values.add);
      source.add(_Snapshot(payload()));
      await tester.pump();
      expect(values.last?.sample.location.observedAt.toUtc(), start);
      source.add(
        _Snapshot({
          ...payload(),
          'observadoEm': Timestamp.fromDate(
            start.add(const Duration(milliseconds: 17)),
          ),
        }),
      );
      await tester.pump();
      expect(values.last?.sample.location.observedAt.toUtc(), start);
      clock = start.add(const Duration(milliseconds: 20));
      await tester.pump(const Duration(seconds: 1));
      expect(
        values.last?.sample.location.observedAt.toUtc(),
        start.add(const Duration(milliseconds: 17)),
      );
      await tester.runAsync(() async {
        await listener.cancel();
        await source.close();
      });
    },
  );
  testWidgets(
    'cache durante a espera retira os dois registros e não os revive depois',
    (tester) async {
      var clock = start;
      final source = StreamController<DocumentSnapshot<Map<String, dynamic>>>();
      final values = <PublicCollectionSample?>[];
      final listener = PublicCollectionFeed(
        snapshots: (_) => source.stream,
        now: () => clock,
      ).watch('public-id').listen(values.add);
      source.add(_Snapshot(payload()));
      await tester.pump();
      source.add(
        _Snapshot({
          ...payload(),
          'observadoEm': Timestamp.fromDate(
            start.add(const Duration(milliseconds: 17)),
          ),
        }),
      );
      await tester.pump();
      source.add(_Snapshot(payload(), cached: true));
      await tester.pump();
      expect(values.last, isNull);
      clock = start.add(const Duration(milliseconds: 20));
      await tester.pump(const Duration(seconds: 1));
      expect(values.last, isNull);
      await tester.runAsync(() async {
        await listener.cancel();
        await source.close();
      });
    },
  );
  testWidgets(
    'troca de sessão e pausa não conservam posição ativa durante espera',
    (tester) async {
      for (final patch in [
        {'sessaoId': 'new-session'},
        {'status': 'pausado'},
        {'publicado': false},
      ]) {
        final source =
            StreamController<DocumentSnapshot<Map<String, dynamic>>>();
        final values = <PublicCollectionSample?>[];
        final listener = PublicCollectionFeed(
          snapshots: (_) => source.stream,
          now: () => start,
        ).watch('public-id').listen(values.add);
        source.add(_Snapshot(payload()));
        await tester.pump();
        expect(values.last, isNotNull);
        source.add(
          _Snapshot({
            ...payload(),
            ...patch,
            'observadoEm': Timestamp.fromDate(
              start.add(const Duration(milliseconds: 17)),
            ),
          }),
        );
        await tester.pump();
        expect(values.last, isNull);
        await tester.runAsync(() async {
          await listener.cancel();
          await source.close();
        });
      }
    },
  );
  testWidgets(
    'erro de acesso retira a posição e religa a leitura automaticamente',
    (tester) async {
      final source =
          StreamController<DocumentSnapshot<Map<String, dynamic>>>.broadcast();
      final values = <PublicCollectionSample?>[];
      var subscriptions = 0;
      final listener = PublicCollectionFeed(
        snapshots: (_) {
          subscriptions++;
          return source.stream;
        },
        now: () => start,
      ).watch('public-id').listen(values.add);
      source.add(_Snapshot(payload()));
      await tester.pump();
      expect(values.last, isNotNull);
      source.addError(StateError('access denied'));
      await tester.pump();
      expect(values.last, isNull);
      await tester.pump(const Duration(seconds: 1));
      expect(subscriptions, greaterThan(1));
      source.add(_Snapshot(payload()));
      await tester.pump();
      expect(values.last, isNotNull);
      await tester.runAsync(() async {
        await listener.cancel();
      });
      await tester.runAsync(() async {
        await source.close();
      });
    },
  );
  test('identificador inválido não inicia leitura', () async {
    var calls = 0;
    final feed = PublicCollectionFeed(
      snapshots: (_) {
        calls++;
        return const Stream.empty();
      },
    );
    await expectLater(
      feed.watch('private/path'),
      emitsError(isA<FormatException>()),
    );
    expect(calls, 0);
  });
}
