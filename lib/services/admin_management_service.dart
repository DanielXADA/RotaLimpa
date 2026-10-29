import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/weekly_resource_reservation.dart';
import 'weekly_reservation_store.dart';

const adminManagedCollections = [
  'veiculos',
  'usuarios',
  'percursos',
  'escalas',
  'cronogramas_publicos',
];

class AdminManagementPolicy {
  static String? archiveBlock(
    String collection,
    String id,
    Map<String, dynamic> current,
    List<Map<String, dynamic>> scales,
    List<Map<String, dynamic>> tracking,
  ) {
    if (!adminManagedCollections.contains(collection)) {
      return 'Cadastro não suportado.';
    }
    if (collection == 'usuarios' && current['tipo'] != 'motorista') {
      return 'Este controle é exclusivo para motoristas.';
    }
    if (collection == 'usuarios' &&
        current['credencialEmAtualizacao'] == true) {
      return 'Conclua a renovação da credencial antes de enviar o motorista à Lixeira.';
    }
    if (collection == 'veiculos' && (current['aparelhoId'] ?? '') != '') {
      return 'Revogue o vínculo do aparelho em Caminhões e aparelhos antes de excluir o caminhão.';
    }
    if (collection == 'escalas' &&
        ['Ativa', 'Disponível'].contains(current['status'])) {
      return 'Cancele a escala ativa ou disponível antes de arquivar.';
    }
    if (collection == 'veiculos' ||
        collection == 'usuarios' ||
        collection == 'percursos') {
      final inUse = scales.any(
        (s) =>
            s['status'] == 'Ativa' &&
            switch (collection) {
              'veiculos' => s['veiculoId'] == id,
              'usuarios' => s['motoristaUid'] == id,
              _ =>
                s['percursosIds'] is List &&
                    (s['percursosIds'] as List).contains(id),
            },
      );
      if (inUse) {
        return 'O cadastro está em uma escala ativa. Cancele ou substitua essa escala primeiro.';
      }
      if (tracking.any(
        (t) =>
            t['status'] != 'concluido' &&
            switch (collection) {
              'veiculos' => t['veiculoId'] == current['nome'],
              'usuarios' =>
                t['motoristaUid'] == id ||
                    t['motoristaEmail'] == current['email'],
              _ => true,
            },
      )) {
        return 'Existe acompanhamento em andamento. Finalize a coleta antes de remover este cadastro.';
      }
    }
    return null;
  }

  static Map<String, dynamic> archivePatch(
    String collection, {
    required bool restore,
  }) => {
    'arquivado': !restore,
    if (collection == 'veiculos' || collection == 'usuarios') 'ativo': restore,
    if (collection == 'usuarios') 'status': restore ? 'ativo' : 'inativo',
    if (collection == 'percursos') 'liberadoOperacao': false,
    if (collection == 'cronogramas_publicos') 'publicado': false,
    if (collection == 'escalas') 'status': restore ? 'Rascunho' : 'Arquivada',
  };
}

class AdminManagementService {
  AdminManagementService({FirebaseFirestore? firestore, String? actorUid})
    : _db = firestore,
      _actorUid = actorUid;
  final FirebaseFirestore? _db;
  final String? _actorUid;
  FirebaseFirestore get db => _db ?? FirebaseFirestore.instance;
  String get actor => _actorUid ?? FirebaseAuth.instance.currentUser!.uid;
  Future<void> moveToTrash(String collection, String id) async {
    var cancelled = false;
    if (collection == 'escalas') {
      final current = await db
          .collection(collection)
          .doc(id)
          .get(const GetOptions(source: Source.server));
      if (['Ativa', 'Disponível'].contains(current.data()?['status'])) {
        await cancelScale(id);
        cancelled = true;
      }
    }
    try {
      await archive(collection, id);
    } catch (_) {
      if (cancelled) {
        throw StateError(
          'A escala foi cancelada, mas o envio à Lixeira ainda não foi confirmado. Atualize e tente Excluir novamente.',
        );
      }
      rethrow;
    }
  }

  void audit(
    Transaction tx,
    String collection,
    String id,
    String action,
    Iterable<String> fields,
  ) {
    tx.set(db.collection('auditoria_administrativa').doc(), {
      'autorUid': actor,
      'cadastro': collection,
      'recursoId': id,
      'acao': action,
      'campos': fields.toList(),
      'criadoEm': FieldValue.serverTimestamp(),
    });
  }

  Future<void> archive(
    String collection,
    String id, {
    bool restore = false,
  }) async {
    if (!adminManagedCollections.contains(collection)) {
      throw StateError('Cadastro não suportado.');
    }
    if (collection == 'usuarios' && id == actor) {
      throw StateError(
        'Sua conta administrativa não pode ser enviada à Lixeira.',
      );
    }
    final scales = await db.collection('escalas').get();
    final tracking = await db.collection('veiculos_ativos').get();
    final ref = db.collection(collection).doc(id);
    await db.runTransaction((tx) async {
      final current = await tx.get(ref);
      if (!current.exists) throw StateError('O cadastro não foi encontrado.');
      final pending = await tx.get(
        db.collection('exclusoes_administrativas').doc('${collection}__$id'),
      );
      if (pending.exists && pending.data()?['fase'] != 'concluida') {
        throw StateError(
          'Este cadastro tem uma exclusão definitiva pendente. Retome a exclusão ou solicite recuperação assistida.',
        );
      }
      if (collection == 'veiculos' &&
          !restore &&
          (current.data()?['aparelhoId'] ?? '') != '') {
        final operation = await tx.get(
          db.collection('caminhoes_operacao').doc(id),
        );
        if (operation.exists && operation.data()?['status'] != 'concluido') {
          throw StateError(
            'Este caminhão tem coleta em andamento ou pausada. Encerre a operação antes de arquivar.',
          );
        }
      }
      final scaleValues = <Map<String, dynamic>>[];
      final assigned = current.data()?['escalaAtualId'];
      if (assigned is String && assigned.isNotEmpty) {
        final latest = await tx.get(db.collection('escalas').doc(assigned));
        if (latest.exists) scaleValues.add(latest.data()!);
      }
      for (final scale in scales.docs) {
        final latest = await tx.get(scale.reference);
        if (latest.exists) scaleValues.add(latest.data()!);
      }
      final trackingValues = <Map<String, dynamic>>[];
      for (final truck in tracking.docs) {
        final latest = await tx.get(truck.reference);
        if (latest.exists) trackingValues.add(latest.data()!);
      }
      if (!restore) {
        final reason = AdminManagementPolicy.archiveBlock(
          collection,
          id,
          current.data()!,
          scaleValues,
          trackingValues,
        );
        if (reason != null) throw StateError(reason);
      } else if (collection == 'usuarios' &&
          current.data()?['tipo'] != 'motorista') {
        throw StateError('Este controle é exclusivo para motoristas.');
      }
      final patch = AdminManagementPolicy.archivePatch(
        collection,
        restore: restore,
      );
      // Restoring an offer preserves its cancellation and historic assignment;
      // it must never become an available offer with old credentials attached.
      if (restore &&
          collection == 'escalas' &&
          current.data()?['modoAtribuicao'] == 'reivindicacao') {
        patch['status'] = 'Cancelada';
      }
      tx.update(ref, {...patch, 'atualizadoEm': FieldValue.serverTimestamp()});
      audit(tx, collection, id, restore ? 'restaurar' : 'arquivar', patch.keys);
    });
  }

  Future<void> cancelScale(String id) async {
    final ref = db.collection('escalas').doc(id);
    await db.runTransaction((tx) async {
      final scale = await tx.get(ref);
      if (!scale.exists) throw StateError('A escala não foi encontrada.');
      final s = scale.data()!;
      if (s['status'] == 'Cancelada') return;
      final executionLock = await tx.get(
        db.doc('escalas/$id/controle/execucao'),
      );
      if (executionLock.exists &&
          executionLock.data()?['status'] != 'concluido') {
        throw StateError(
          'Existe uma execução diária iniciada ou pausada. Encerre essa coleta antes de cancelar a escala.',
        );
      }
      final offer = s['modoAtribuicao'] == 'reivindicacao';
      if (s['status'] != 'Ativa' && !(offer && s['status'] == 'Disponível')) {
        throw StateError(
          'Somente escalas ativas ou disponíveis podem ser canceladas.',
        );
      }
      String? identifier(dynamic value) =>
          value is String && value.isNotEmpty && !value.contains('/')
          ? value
          : null;
      final vehicleId = identifier(s['veiculoId']);
      final driverId = identifier(s['motoristaUid']);
      final executionId = identifier(s['identificadorExecucao']);
      if ((offer && (s['veiculoId'] ?? '') != '') ||
          (offer &&
              s['status'] == 'Disponível' &&
              (s['motoristaUid'] ?? '') != '') ||
          (!offer && (vehicleId == null || driverId == null)) ||
          (offer &&
              s['status'] == 'Ativa' &&
              (driverId == null ||
                  executionId == null ||
                  !RegExp(r'^EXEC-[A-F0-9]{16}$').hasMatch(executionId)))) {
        throw StateError(
          'A escala está incompleta. Revise os vínculos antes de cancelar.',
        );
      }
      final vehicleRef = vehicleId == null
          ? null
          : db.collection('veiculos').doc(vehicleId);
      final userRef = driverId == null
          ? null
          : db.collection('usuarios').doc(driverId);
      final vehicle = vehicleRef == null ? null : await tx.get(vehicleRef);
      final user = userRef == null ? null : await tx.get(userRef);
      final trackingId = offer
          ? executionId
          : identifier(vehicle?.data()?['nome']);
      final active = trackingId == null
          ? null
          : await tx.get(db.collection('veiculos_ativos').doc(trackingId));
      if (active?.exists == true && active?.data()?['status'] != 'concluido') {
        throw StateError(
          'Finalize o acompanhamento antes de cancelar a escala.',
        );
      }
      final routes = <DocumentSnapshot<Map<String, dynamic>>>[];
      for (final routeId
          in (s['rotasIds'] as List? ?? []).whereType<String>()) {
        routes.add(await tx.get(db.collection('rotas').doc(routeId)));
      }
      final store = WeeklyReservationStore(db);
      final prepared = offer || identifier(s['linhaId']) == null
          ? null
          : await store.prepare(
              tx,
              WeeklyResourceReservation(
                terminalId: s['terminalId'] as String,
                scheduleId: id,
                driverId: s['motoristaUid'] as String,
                vehicleId: s['veiculoId'] as String,
                lineId: s['linhaId'] as String,
                days: List<int>.from(s['diasSemana'] as List),
                shift: s['turno'] as String,
              ),
              release: true,
            );
      if (prepared != null) store.write(tx, prepared);
      tx.update(ref, {
        'status': 'Cancelada',
        'atualizadoEm': FieldValue.serverTimestamp(),
      });
      if (vehicle?.exists == true && vehicle?.data()?['escalaAtualId'] == id) {
        tx.update(vehicleRef!, {'escalaAtualId': ''});
      }
      if (user?.exists == true && user?.data()?['escalaAtualId'] == id) {
        tx.update(userRef!, {'escalaAtualId': ''});
      }
      for (final route in routes) {
        if (route.exists && route.data()?['escalaId'] == id) {
          tx.update(route.reference, {'status': 'Cancelada'});
        }
      }
      audit(tx, 'escalas', id, 'cancelar', ['status']);
    });
  }
}
