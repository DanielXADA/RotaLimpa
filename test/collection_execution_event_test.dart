import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:coleta_gps/features/citizen/data/collection_execution_event.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final started = DateTime(2026, 10, 19, 10);
  Map<String, dynamic> valid() => {
    'municipioId': 1501402,
    'sessaoId': 'LINHA-01_1792404000000',
    'revisao': 'rev-1',
    'iniciadoEm': Timestamp.fromDate(started),
    'atualizadoEm': Timestamp.fromDate(started),
    'status': 'coletando',
  };

  test('execução ativa libera o aviso de início sem posição', () {
    final event = CollectionExecutionEvent.fromMap(valid());
    expect(event.activeAt(started.add(const Duration(hours: 2))), isTrue);
    expect(event.activeAt(started.add(const Duration(hours: 19))), isFalse);
  });

  test('evento pausado ou com campo extra não fica ativo', () {
    final paused = CollectionExecutionEvent.fromMap({
      ...valid(),
      'status': 'pausado',
    });
    expect(paused.activeAt(started.add(const Duration(minutes: 1))), isFalse);
    expect(
      () => CollectionExecutionEvent.fromMap({...valid(), 'email': 'x@y'}),
      throwsFormatException,
    );
  });
  test(
    'evento de ontem não anuncia uma nova coleta após meia-noite em Belém',
    () {
      final old = CollectionExecutionEvent(
        sessionId: 's',
        revision: 'r',
        startedAt: DateTime.utc(2026, 10, 24, 2, 50),
        updatedAt: DateTime.utc(2026, 10, 24, 2, 50),
        status: 'coletando',
      );
      expect(old.activeAt(DateTime.utc(2026, 10, 24, 2, 59)), isTrue);
      expect(old.activeAt(DateTime.utc(2026, 10, 24, 3, 1)), isFalse);
    },
  );
  test(
    'encerramento vale apenas para a sessão, revisão e dia correspondentes',
    () {
      final end = CollectionExecutionEvent(
        sessionId: 's',
        revision: 'r',
        startedAt: DateTime.utc(2026, 10, 24, 10),
        updatedAt: DateTime.utc(2026, 10, 24, 11),
        status: 'concluido',
      );
      final now = DateTime.utc(2026, 10, 24, 12);
      expect(end.completedAt(now, revision: 'r', sessionId: 's'), isTrue);
      expect(end.completedAt(now, revision: 'other', sessionId: 's'), isFalse);
      expect(end.completedAt(now, revision: 'r', sessionId: 'other'), isFalse);
      expect(
        end.completedAt(DateTime.utc(2026, 10, 25, 12), revision: 'r'),
        isFalse,
      );
    },
  );
  test(
    'GPS novo pode anteceder o evento, mas GPS de sessão antiga não retorna',
    () {
      final event = CollectionExecutionEvent(
        sessionId: 'route_1791540000001',
        revision: 'r',
        startedAt: started,
        updatedAt: started,
        status: 'coletando',
      );
      expect(event.acceptsSampleSession('route_1791540000002'), true);
      expect(event.acceptsSampleSession('route_1791540000000'), false);
      expect(event.acceptsSampleSession('other_1791540000002'), false);
      expect(event.acceptsSampleSession('invalid'), false);
    },
  );
}
