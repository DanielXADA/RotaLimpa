import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../../models/collection_route_model.dart';
import '../../../../services/truck_device_service.dart';
import '../../domain/models/daily_execution.dart';

class FirestoreDailyExecution implements DailyExecutionCoordinator {
  FirestoreDailyExecution({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    this.requireDevice = true,
    this.deviceService,
  }) : db = firestore ?? FirebaseFirestore.instance,
       auth = auth ?? FirebaseAuth.instance;
  final bool requireDevice;
  final TruckDeviceService? deviceService;
  final FirebaseFirestore db;
  final FirebaseAuth auth;
  String get uid => auth.currentUser?.uid ?? '';

  @override
  Future<void> start(DailyExecution execution) async {
    final owner = uid;
    if (owner.isEmpty) {
      throw StateError('Entre novamente na conta do motorista.');
    }
    final binding = requireDevice
        ? await (deviceService ?? TruckDeviceService(firestore: db, auth: auth))
              .current()
        : null;
    await db
        .runTransaction((tx) async {
          final profile = await tx.get(db.collection('usuarios').doc(owner));
          final scale = await tx.get(
            db.collection('escalas').doc(execution.scaleId),
          );
          final dailyRef = db.doc(execution.path),
              lockRef = db.doc(execution.lockPath);
          final daily = await tx.get(dailyRef), lock = await tx.get(lockRef);
          final boundTruck =
              daily.data()?['caminhaoId']?.toString() ?? binding?.truckId;
          final truckRef = boundTruck == null
              ? null
              : db.doc('caminhoes_operacao/$boundTruck');
          final truckLock = truckRef == null ? null : await tx.get(truckRef);
          if (requireDevice && !daily.exists && binding == null) {
            throw StateError(
              'Identifique este caminhão antes de iniciar a coleta.',
            );
          }
          if (daily.data()?['aparelhoId'] != null &&
              daily.data()?['aparelhoId'] != binding?.deviceId) {
            throw StateError(
              'Retome a coleta no aparelho do caminhão que iniciou o percurso.',
            );
          }
          if (binding != null &&
              profile.data()?['terminalId'] != binding.terminalId) {
            throw StateError(
              'O motorista e o caminhão precisam pertencer ao mesmo terminal.',
            );
          }
          final assignedTruck = scale.data()?['veiculoId']?.toString() ?? '';
          if (!daily.exists &&
              binding != null &&
              assignedTruck.isNotEmpty &&
              assignedTruck != binding.truckId) {
            throw StateError(
              'A escala está atribuída a outro caminhão. Peça à central para revisar.',
            );
          }
          if (truckLock != null &&
              truckLock.exists &&
              truckLock.data()?['status'] != 'concluido' &&
              (truckLock.data()?['execucaoId'] != execution.id ||
                  truckLock.data()?['sessaoId'] != execution.sessionId ||
                  truckLock.data()?['motoristaUid'] != owner)) {
            throw StateError(
              'Este caminhão já tem uma coleta em andamento ou pausada.',
            );
          }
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
              if (binding != null) ...binding.executionFields,
              if (binding != null)
                'motoristaNome': profile.data()?['nome'] ?? 'Motorista',
              if (binding != null) 'percursoNome': execution.route.bairro,
            },
            'status': 'coletando',
            'atualizadoEm': FieldValue.serverTimestamp(),
          };
          tx.set(dailyRef, data);
          tx.set(lockRef, data);
          if (data['caminhaoId'] != null && truckRef != null) {
            tx.set(truckRef, data);
          }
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
          if (data['caminhaoId'] != null) {
            tx.set(db.doc('caminhoes_operacao/${data['caminhaoId']}'), data);
          }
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
        if (requireDevice) {
          unawaited(() async {
            try {
              final binding = await (deviceService ?? TruckDeviceService(firestore: db, auth: auth)).current();
              if (binding != null && !controller.isClosed) {
                listen('aparelhos_caminhoes/${binding.deviceId}', (d) => d['ativo'] == true && d['caminhaoId'] == binding.truckId);
              }
            } catch (_) {
              // Falha transitória não revoga uma coleta: as gravações continuam protegidas pelo servidor.
            }
          }());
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
