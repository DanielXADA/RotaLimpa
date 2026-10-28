// Firestore doubles isolate transaction ordering and writes from the network.
// ignore_for_file: subtype_of_sealed_class
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:coleta_gps/services/admin_management_service.dart';

class _Ref extends Fake implements DocumentReference<Map<String, dynamic>> {
  _Ref(this.path);
  @override
  final String path;
}

class _Collection extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  _Collection(this.path);
  @override
  final String path;
  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) {
    if (path != null && (path.isEmpty || path.contains('/'))) {
      throw ArgumentError('Invalid document id');
    }
    return _Ref('${this.path}/${path ?? 'audit'}');
  }
}

class _Snapshot extends Fake implements DocumentSnapshot<Map<String, dynamic>> {
  _Snapshot(this.reference, this.value);
  @override
  final DocumentReference<Map<String, dynamic>> reference;
  final Map<String, dynamic>? value;
  @override
  bool get exists => value != null;
  @override
  Map<String, dynamic>? data() => value;
}

class _Tx extends Fake implements Transaction {
  _Tx(this.values);
  final Map<String, Map<String, dynamic>> values;
  final reads = <String>[];
  final writes = <String, Map<String, dynamic>>{};
  @override
  Future<DocumentSnapshot<T>> get<T extends Object?>(
    DocumentReference<T> ref,
  ) async {
    expect(
      writes,
      isEmpty,
      reason: 'All transaction reads must precede writes',
    );
    reads.add(ref.path);
    return _Snapshot(_Ref(ref.path), values[ref.path]) as DocumentSnapshot<T>;
  }

  @override
  Transaction update(DocumentReference ref, Map<String, dynamic> data) {
    writes[ref.path] = data;
    return this;
  }

  @override
  Transaction set<T>(DocumentReference<T> ref, T data, [SetOptions? options]) {
    writes[ref.path] = Map<String, dynamic>.from(data as Map);
    return this;
  }
}

class _Db extends Fake implements FirebaseFirestore {
  _Db(Map<String, Map<String, dynamic>> values) : tx = _Tx(values);
  final _Tx tx;
  @override
  DocumentReference<Map<String, dynamic>> doc(String path) => _Ref(path);
  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      _Collection(path);
  @override
  Future<T> runTransaction<T>(
    TransactionHandler<T> handler, {
    Duration timeout = const Duration(seconds: 30),
    int maxAttempts = 5,
  }) => handler(tx);
}

const execution = 'EXEC-A1B2C3D4E5F60708';
Map<String, Map<String, dynamic>> claimed() => {
  'escalas/s': {
    'modoAtribuicao': 'reivindicacao',
    'status': 'Ativa',
    'motoristaUid': 'driver',
    'veiculoId': '',
    'identificadorExecucao': execution,
    'linhaId': 'TN:L1',
    'rotasIds': ['r', 'unrelated'],
  },
  'usuarios/driver': {'escalaAtualId': 's'},
  'rotas/r': {'escalaId': 's', 'status': 'Pendente'},
  'rotas/unrelated': {'escalaId': 'other', 'status': 'Pendente'},
};

Future<void> _cancel(_Db db) =>
    AdminManagementService(firestore: db, actorUid: 'admin').cancelScale('s');

void main() {
  test(
    'claimed scale needs no vehicle or weekly reservations and releases only its own routes',
    () async {
      final db = _Db(claimed());
      await _cancel(db);
      expect(db.tx.writes['escalas/s']?['status'], 'Cancelada');
      expect(db.tx.writes['usuarios/driver']?['escalaAtualId'], '');
      expect(db.tx.writes['rotas/r']?['status'], 'Cancelada');
      expect(db.tx.writes.containsKey('rotas/unrelated'), isFalse);
      expect(
        db.tx.reads.any(
          (p) =>
              p.startsWith('veiculos/') || p.startsWith('reservas_semanais/'),
        ),
        isFalse,
      );
      expect(
        db.tx.writes['auditoria_administrativa/audit']?['acao'],
        'cancelar',
      );
    },
  );
  test('available offer can be withdrawn before a driver claims it', () async {
    final db = _Db({
      'escalas/s': {
        'modoAtribuicao': 'reivindicacao',
        'status': 'Disponível',
        'veiculoId': '',
        'motoristaUid': '',
      },
    });
    await _cancel(db);
    expect(db.tx.writes['escalas/s']?['status'], 'Cancelada');
    expect(db.tx.reads, ['escalas/s', 'escalas/s/controle/execucao']);
  });
  test(
    'active, paused or unknown tracking blocks cancellation regardless of sample age',
    () async {
      for (final status in ['em_rota', 'pausado', 'desvio', 'unknown']) {
        final values = claimed();
        values['veiculos_ativos/$execution'] = {
          'status': status,
          'atualizadoEm': Timestamp(0, 0),
        };
        final db = _Db(values);
        await expectLater(_cancel(db), throwsStateError);
        expect(db.tx.writes, isEmpty);
      }
    },
  );
  test(
    'completed tracking permits cancellation without deleting history',
    () async {
      final values = claimed();
      values['veiculos_ativos/$execution'] = {'status': 'concluido'};
      final db = _Db(values);
      await _cancel(db);
      expect(db.tx.writes.containsKey('veiculos_ativos/$execution'), isFalse);
    },
  );
  test(
    'driver already assigned to a newer scale keeps that assignment',
    () async {
      final values = claimed();
      values['usuarios/driver'] = {'escalaAtualId': 'new'};
      final db = _Db(values);
      await _cancel(db);
      expect(db.tx.writes.containsKey('usuarios/driver'), isFalse);
    },
  );
  test(
    'repeated cancellation is idempotent and does not duplicate audit',
    () async {
      final db = _Db({
        'escalas/s': {'status': 'Cancelada'},
      });
      await _cancel(db);
      expect(db.tx.writes, isEmpty);
    },
  );
  test('incomplete active offer fails without any partial writes', () async {
    final values = claimed();
    values['escalas/s']!.remove('identificadorExecucao');
    final db = _Db(values);
    await expectLater(_cancel(db), throwsStateError);
    expect(db.tx.writes, isEmpty);
  });
  test(
    'administrative scale releases its weekly slots but preserves another owner',
    () async {
      final values = claimed();
      values['escalas/s'] = {
        'status': 'Ativa',
        'motoristaUid': 'driver',
        'veiculoId': 'truck',
        'terminalId': 'TN',
        'linhaId': 'TN:L1',
        'diasSemana': [2, 4],
        'turno': 'Manhã',
      };
      values['veiculos/truck'] = {'nome': 'Caminhão 05', 'escalaAtualId': 's'};
      for (final entry in {
        'motorista': 'driver',
        'veiculo': 'truck',
        'linha': 'TN:L1',
      }.entries) {
        values['reservas_semanais/${entry.key}_${entry.value}'] = {
          'tipoRecurso': entry.key,
          'recursoId': entry.value,
          'ocupacoes': {'2_manha': 's', '4_manha': 'another'},
        };
      }
      final db = _Db(values);
      await _cancel(db);
      expect(db.tx.writes['veiculos/truck']?['escalaAtualId'], '');
      expect(db.tx.writes['reservas_semanais/linha_TN:L1']?['ocupacoes'], {
        '4_manha': 'another',
      });
    },
  );
  test('available offer cannot bypass cancellation by being archived', () {
    expect(
      AdminManagementPolicy.archiveBlock(
        'escalas',
        's',
        {'status': 'Disponível'},
        [],
        [],
      ),
      isNotNull,
    );
  });
  test(
    'daily execution blocks cancellation even before the first GPS position',
    () async {
      final values = claimed();
      values['escalas/s/controle/execucao'] = {'status': 'coletando'};
      final db = _Db(values);
      await expectLater(_cancel(db), throwsStateError);
      expect(db.tx.writes, isEmpty);
    },
  );
}
