import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../../models/collection_route_model.dart';
import '../../domain/models/daily_execution.dart';

class FirestoreDailyExecution implements DailyExecutionCoordinator {
  FirestoreDailyExecution({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : db = firestore ?? FirebaseFirestore.instance,
      auth = auth ?? FirebaseAuth.instance;
  final FirebaseFirestore db;
  final FirebaseAuth auth;
  String get uid => auth.currentUser?.uid ?? '';

  @override
  Future<void> start(DailyExecution execution) async {
    final owner = uid;
    if (owner.isEmpty) {
      throw StateError('Entre novamente na conta do motorista.');
    }
    await db
        .runTransaction((tx) async {
          final profile = await tx.get(db.collection('usuarios').doc(owner));
          final scale = await tx.get(
            db.collection('escalas').doc(execution.scaleId),
          );
          final dailyRef = db.doc(execution.path),
              lockRef = db.doc(execution.lockPath);
          final daily = await tx.get(dailyRef), lock = await tx.get(lockRef);
          if (uid != owner ||
              profile.data()?['ativo'] == false ||
              profile.data()?['arquivado'] == true ||
              profile.data()?['escalaAtualId'] != execution.scaleId ||
              scale.data()?['status'] != 'Ativa' ||
              scale.data()?['motoristaUid'] != owner ||
              !(scale.data()?['rotasIds'] is List &&
                  (scale.data()!['rotasIds'] as List).contains(
                    execution.route.id,
                  ))) {
            throw StateError(
              'Esta escala não está mais atribuída à sua conta. Atualize suas escalas.',
            );
          }
          if (daily.exists &&
              (daily.data()?['status'] == 'concluido' ||
                  daily.data()?['sessaoId'] != execution.sessionId ||
                  daily.data()?['motoristaUid'] != owner)) {
            throw StateError(
              'Esta etapa já foi iniciada ou encerrada neste dia. Retome no aparelho que iniciou a coleta ou solicite revisão.',
            );
          }
          if (lock.exists &&
              lock.data()?['status'] != 'concluido' &&
              (lock.data()?['execucaoId'] != execution.id ||
                  lock.data()?['sessaoId'] != execution.sessionId)) {
            throw StateError(
              'Existe uma coleta em andamento nesta escala. Retome e encerre essa coleta antes de iniciar outra etapa.',
            );
          }
          final data = <String, dynamic>{
            if (daily.exists)
              ...daily.data()!
            else ...{
              'execucaoId': execution.id,
              'sessaoId': execution.sessionId,
              'escalaId': execution.scaleId,
              'rotaId': execution.route.id,
              'motoristaUid': owner,
              'veiculoId': execution.route.veiculo,
              'diaOperacao': execution.day,
              'iniciadoEm': Timestamp.fromDate(execution.start),
            },
            'status': 'coletando',
            'atualizadoEm': FieldValue.serverTimestamp(),
          };
          tx.set(dailyRef, data);
          tx.set(lockRef, data);
        })
        .timeout(const Duration(seconds: 15));
  }

  @override
  Future<void> pause(DailyExecution execution) async {
    final owner = uid;
    await db
        .runTransaction((tx) async {
          final dailyRef = db.doc(execution.path),
              lockRef = db.doc(execution.lockPath);
          final daily = await tx.get(dailyRef), lock = await tx.get(lockRef);
          if (!daily.exists) return; // Start may have failed before committing.
          if (daily.data()?['status'] == 'concluido') return;
          if (owner.isEmpty ||
              uid != owner ||
              daily.data()?['motoristaUid'] != owner ||
              daily.data()?['sessaoId'] != execution.sessionId ||
              lock.data()?['sessaoId'] != execution.sessionId) {
            throw StateError(
              'A execução mudou. O progresso local foi preservado.',
            );
          }
          final data = {
            ...daily.data()!,
            'status': 'pausado',
            'atualizadoEm': FieldValue.serverTimestamp(),
          };
          tx.set(dailyRef, data);
          tx.set(lockRef, data);
        })
        .timeout(const Duration(seconds: 12));
  }

  @override
  Stream<bool> authorization(CollectionRouteModel route) {
    final owner = uid;
    late StreamController<bool> controller;
    final subscriptions = <StreamSubscription<dynamic>>[];
    void revoked() {
      if (!controller.isClosed) controller.add(false);
    }

    void listen(String path, bool Function(Map<String, dynamic>) valid) {
      subscriptions.add(
        db
            .doc(path)
            .snapshots(includeMetadataChanges: true)
            .listen(
              (s) {
                if (s.metadata.isFromCache || s.metadata.hasPendingWrites) {
                  return;
                }
                if (!s.exists || !valid(s.data()!)) revoked();
              },
              onError: (Object e) {
                if (e is FirebaseException &&
                    ['permission-denied', 'unauthenticated'].contains(e.code)) {
                  revoked();
                }
              },
            ),
      );
    }

    controller = StreamController<bool>(
      onListen: () {
        if (owner.isEmpty) {
          revoked();
          return;
        }
        listen(
          'usuarios/$owner',
          (p) =>
              p['ativo'] != false &&
              p['arquivado'] != true &&
              p['escalaAtualId'] == route.escalaId,
        );
        listen(
          'escalas/${route.escalaId}',
          (s) =>
              s['status'] == 'Ativa' &&
              s['motoristaUid'] == owner &&
              s['rotasIds'] is List &&
              (s['rotasIds'] as List).contains(route.id),
        );
        subscriptions.add(
          auth.authStateChanges().listen((u) {
            if (u?.uid != owner) revoked();
          }),
        );
      },
      onCancel: () async {
        for (final s in subscriptions) {
          await s.cancel();
        }
      },
    );
    return controller.stream.distinct();
  }
}
