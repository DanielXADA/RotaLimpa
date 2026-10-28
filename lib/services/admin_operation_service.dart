import 'package:firebase_auth/firebase_auth.dart';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/operation_draft.dart';
import '../models/weekly_resource_reservation.dart';
import 'weekly_reservation_store.dart';
import '../models/schedule_definition.dart';

class AdminOperationService {
  AdminOperationService({FirebaseFirestore? firestore, String? actorUid})
    : _custom = firestore,
      _actorUid = actorUid;
  final String? _actorUid;
  void audit(
    Transaction tx,
    String collection,
    String id,
    String action,
    List<String> fields,
  ) {
    final uid = _actorUid ?? FirebaseAuth.instance.currentUser!.uid;
    tx.set(db.collection('auditoria_administrativa').doc(), {
      'autorUid': uid,
      'cadastro': collection,
      'recursoId': id,
      'acao': action,
      'campos': fields,
      'criadoEm': FieldValue.serverTimestamp(),
    });
  }

  final FirebaseFirestore? _custom;
  FirebaseFirestore get db => _custom ?? FirebaseFirestore.instance;
  Future<OperationCatalog> catalog() async {
    final results = await Future.wait([
      db.collection('usuarios').where('tipo', isEqualTo: 'motorista').get(),
      db.collection('veiculos').where('ativo', isEqualTo: true).get(),
      db.collection('percursos').get(),
      db.collection('terminais').get(),
      db.collection('linhas').get(),
    ]);
    List<OperationOption> options(int index) =>
        results[index].docs
            .where(
              (d) =>
                  d.data()['arquivado'] != true && d.data()['ativo'] != false,
            )
            .map((d) {
              final data = d.data();
              return OperationOption(
                d.id,
                (data['nome'] ??
                        data['motorista'] ??
                        data['bairro'] ??
                        data['email'] ??
                        d.id)
                    .toString(),
                email: (data['email'] ?? '').toString(),
                terminalId: data['terminalId'] as String?,
                courseIds: List<String>.unmodifiable(
                  (data['percursosIds'] as List? ?? []).whereType<String>(),
                ),
                operational: data['liberadoOperacao'] == true,
              );
            })
            .toList()
          ..sort((a, b) => a.name.compareTo(b.name));
    return OperationCatalog(
      drivers: options(0),
      vehicles: options(1),
      courses: options(2),
      terminals: options(3),
      lines: options(4),
    );
  }

  Future<String> saveDraft(OperationDraft draft, {String? id}) async {
    final ref = db.collection('escalas').doc(id);
    final data = draft.toMap(ref.id);
    await db.runTransaction((txn) async {
      if (id != null) {
        final current = await txn.get(ref);
        if (!current.exists ||
            current.data()?['status'] != 'Rascunho' ||
            current.data()?['arquivado'] == true) {
          throw StateError('Somente rascunhos podem ser editados.');
        }
      }
      DocumentSnapshot<Map<String, dynamic>>? profile, vehicle;
      if (!draft.selfService) {
        profile = await txn.get(
          db.collection('usuarios').doc(draft.driver!.id),
        );
        vehicle = await txn.get(
          db.collection('veiculos').doc(draft.vehicle!.id),
        );
        if (profile.data()?['tipo'] != 'motorista' ||
            profile.data()?['ativo'] == false ||
            profile.data()?['arquivado'] == true ||
            vehicle.data()?['ativo'] != true) {
          throw StateError(
            'Motorista ou veículo indisponível. Atualize os cadastros.',
          );
        }
      }
      if (draft.terminalId != null) {
        final terminal = await txn.get(
          db.collection('terminais').doc(draft.terminalId),
        );
        final line = await txn.get(db.collection('linhas').doc(draft.lineId));
        if (terminal.data()?['ativo'] != true ||
            line.data()?['ativo'] != true ||
            line.data()?['terminalId'] != draft.terminalId ||
            (!draft.selfService &&
                (profile?.data()?['terminalId'] != draft.terminalId ||
                    vehicle?.data()?['terminalId'] != draft.terminalId)) ||
            jsonEncode(line.data()?['percursosIds']) !=
                jsonEncode(draft.courses.map((c) => c.id).toList())) {
          throw StateError(
            'Confira o terminal do motorista, caminhão e a sequência da linha.',
          );
        }
      }
      for (final course in draft.courses) {
        final doc = await txn.get(db.collection('percursos').doc(course.id));
        if (!doc.exists || doc.data()?['arquivado'] == true) {
          throw StateError('Percurso não encontrado.');
        }
        NeighborhoodCourse.fromMap(doc.id, doc.data()!);
      }
      final patch = <String, dynamic>{
        ...data,
        if (id == null) 'criadoEm': FieldValue.serverTimestamp(),
        'atualizadoEm': FieldValue.serverTimestamp(),
        'bairrosSequencia': draft.courses.map((c) => c.name).toList(),
        if (!draft.selfService) 'veiculoNome': draft.vehicle!.name,
      };
      if (id == null) {
        txn.set(ref, patch);
      } else {
        txn.update(ref, patch);
      }
    });
    return ref.id;
  }

  Future<void> releaseCourse(String id, NeighborhoodCourse expected) async {
    await db.runTransaction((txn) async {
      final ref = db.collection('percursos').doc(id);
      final latest = await txn.get(ref);
      if (!latest.exists || latest.data()?['arquivado'] == true) {
        throw StateError('Percurso não encontrado.');
      }
      final actual = NeighborhoodCourse.fromMap(id, latest.data()!);
      if (expected.id != id ||
          jsonEncode(actual.pontos) != jsonEncode(expected.pontos) ||
          actual.bairro != expected.bairro ||
          actual.tempoEstimado != expected.tempoEstimado) {
        throw StateError('O percurso mudou. Feche e abra a revisão novamente.');
      }
      if (actual.pontos
              .map((p) => (p['latitude'], p['longitude']))
              .toSet()
              .length <
          2) {
        throw StateError('O percurso precisa de pontos distintos.');
      }
      txn.update(ref, {
        'liberadoOperacao': true,
        'somenteTeste': false,
        'revisadoEm': FieldValue.serverTimestamp(),
      });
      audit(txn, 'percursos', id, 'liberar', [
        'liberadoOperacao',
        'somenteTeste',
      ]);
    });
  }

  Future<void> reconcileVehicle(String id) async {
    await db.runTransaction((txn) async {
      final ref = db.collection('escalas').doc(id);
      final target = await txn.get(ref);
      if (!target.exists || target.data()?['status'] != 'Ativa') {
        throw StateError('A escala precisa estar ativa.');
      }
      if (target.data()?['linhaId'] != null) {
        throw StateError(
          'Cancele e revise a atribuição da linha para corrigir o vínculo.',
        );
      }
      final scale = ScheduleDefinition.fromMap(id, target.data()!);
      final profile = await txn.get(
        db.collection('usuarios').doc(scale.motoristaUid),
      );
      if (profile.data()?['tipo'] != 'motorista' ||
          profile.data()?['ativo'] == false ||
          profile.data()?['arquivado'] == true ||
          profile.data()?['fonteEscalas'] != 'uid' ||
          profile.data()?['escalaAtualId'] != id) {
        throw StateError('A escala não é a atribuição atual desta conta.');
      }
      final vehicleRef = db.collection('veiculos').doc(scale.veiculoId);
      final vehicle = await txn.get(vehicleRef);
      if (vehicle.data()?['ativo'] != true ||
          vehicle.data()?['nome'] is! String) {
        throw StateError('Veículo indisponível.');
      }
      final active = await txn.get(
        db.collection('veiculos_ativos').doc(vehicle.data()!['nome']),
      );
      if (active.exists && active.data()?['status'] != 'concluido') {
        throw StateError(
          'Finalize o acompanhamento do veículo antes de corrigir a atribuição.',
        );
      }
      final courses = <String, NeighborhoodCourse>{};
      for (final stage in scale.etapas) {
        final course = await txn.get(
          db.collection('percursos').doc(stage.percursoId),
        );
        if (!course.exists || course.data()?['arquivado'] == true) {
          throw StateError('Percurso não encontrado.');
        }
        courses[course.id] = NeighborhoodCourse.fromMap(
          course.id,
          course.data()!,
        );
      }
      // Validate the existing assignment before changing the vehicle reservation.
      scale.materializar(
        uid: scale.motoristaUid,
        veiculo: vehicle.data()!,
        percursos: courses,
      );
      final reserved = vehicle.data()?['escalaAtualId'];
      DocumentSnapshot<Map<String, dynamic>>? other;
      final otherRoutes = <DocumentSnapshot<Map<String, dynamic>>>[];
      if (reserved is String && reserved.isNotEmpty && reserved != id) {
        other = await txn.get(db.collection('escalas').doc(reserved));
        if (other.exists) {
          final definition = ScheduleDefinition.fromMap(
            other.id,
            other.data()!,
          );
          if (definition.veiculoId != scale.veiculoId) {
            throw StateError(
              'Reserva inconsistente. Revise o cadastro do veículo.',
            );
          }
          for (final stage in definition.etapas) {
            final route = await txn.get(
              db.collection('rotas').doc(stage.rotaId),
            );
            if (route.exists &&
                route.data()?['escalaId'] == other.id &&
                route.data()?['motoristaUid'] == definition.motoristaUid) {
              otherRoutes.add(route);
            }
          }
        }
      }
      if (other?.data()?['status'] == 'Ativa') {
        txn.update(other!.reference, {
          'status': 'Cancelada',
          'canceladoEm': FieldValue.serverTimestamp(),
        });
        for (final route in otherRoutes) {
          txn.update(route.reference, {'status': 'Cancelada'});
        }
      }
      txn.update(vehicleRef, {'escalaAtualId': id});
      audit(txn, 'escalas', id, 'atribuir', [
        'status',
        'veiculoId',
        'motoristaUid',
      ]);
      txn.update(ref, {'vinculoConferidoEm': FieldValue.serverTimestamp()});
    });
  }

  Future<void> activate(String id) async {
    await db.runTransaction((txn) async {
      final ref = db.collection('escalas').doc(id);
      final doc = await txn.get(ref);
      if (!doc.exists ||
          doc.data()?['arquivado'] == true ||
          doc.data()?['status'] != 'Rascunho') {
        throw StateError('Somente uma escala em rascunho pode ser ativada.');
      }
      if (doc.data()?['modoAtribuicao'] == 'reivindicacao') {
        final data = doc.data()!;
        final terminalId = data['terminalId'];
        final lineId = data['linhaId'];
        if (terminalId is! String || lineId is! String) {
          throw StateError(
            'A oferta precisa estar vinculada a terminal e linha.',
          );
        }
        final terminal = await txn.get(
          db.collection('terminais').doc(terminalId),
        );
        final line = await txn.get(db.collection('linhas').doc(lineId));
        if (terminal.data()?['ativo'] != true ||
            line.data()?['ativo'] != true ||
            line.data()?['terminalId'] != terminalId ||
            jsonEncode(line.data()?['percursosIds']) !=
                jsonEncode(data['percursosIds'])) {
          throw StateError('O terminal ou a linha mudou. Revise a oferta.');
        }
        for (final courseId
            in (data['percursosIds'] as List).whereType<String>()) {
          final course = await txn.get(
            db.collection('percursos').doc(courseId),
          );
          if (!course.exists ||
              course.data()?['arquivado'] == true ||
              course.data()?['liberadoOperacao'] != true) {
            throw StateError('Há percurso sem liberação para operação.');
          }
        }
        txn.update(ref, {
          'status': 'Disponível',
          'publicadoEm': FieldValue.serverTimestamp(),
        });
        audit(txn, 'escalas', id, 'disponibilizar', [
          'status',
          'turno',
          'diasSemana',
          'linhaId',
        ]);
        return;
      }
      final scale = ScheduleDefinition.fromMap(id, doc.data()!);
      final terminalId = doc.data()?['terminalId'];
      WeeklyResourceReservation? reservation;
      if (terminalId != null || doc.data()?['linhaId'] != null) {
        final policy = await txn.get(
          db.collection('configuracao_administrativa').doc('reservas_semanais'),
        );
        if (policy.data()?['versao'] != 1) {
          throw StateError(
            'Atribuição por linha pendente de ativação das regras. O rascunho foi preservado.',
          );
        }
        if (scale.dataColeta != null) {
          throw StateError('Esta atribuição aceita somente repetição semanal.');
        }
        reservation = WeeklyResourceReservation(
          terminalId: terminalId as String,
          scheduleId: id,
          driverId: scale.motoristaUid,
          vehicleId: scale.veiculoId,
          lineId: doc.data()!['linhaId'] as String,
          days: scale.diasSemana,
          shift: scale.turno,
        );
        final terminal = await txn.get(
          db.collection('terminais').doc(terminalId),
        );
        final line = await txn.get(
          db.collection('linhas').doc(reservation.lineId),
        );
        if (terminal.data()?['ativo'] != true ||
            line.data()?['ativo'] != true ||
            line.data()?['terminalId'] != terminalId ||
            jsonEncode(line.data()?['percursosIds']) !=
                jsonEncode(scale.etapas.map((e) => e.percursoId).toList())) {
          throw StateError('A linha mudou. Revise o rascunho antes de ativar.');
        }
      }

      final profileRef = db.collection('usuarios').doc(scale.motoristaUid);
      final profile = await txn.get(profileRef);
      final vehicleRef = db.collection('veiculos').doc(scale.veiculoId);
      final vehicle = await txn.get(vehicleRef);
      if (profile.data()?['tipo'] != 'motorista' ||
          profile.data()?['ativo'] == false ||
          profile.data()?['arquivado'] == true ||
          vehicle.data()?['ativo'] != true) {
        throw StateError('Motorista ou veículo indisponível.');
      }
      final courses = <String, NeighborhoodCourse>{};
      for (final stage in scale.etapas) {
        final course = await txn.get(
          db.collection('percursos').doc(stage.percursoId),
        );
        if (!course.exists ||
            course.data()?['arquivado'] == true ||
            course.data()?['liberadoOperacao'] != true) {
          throw StateError(
            'Há percurso sem liberação para operação. O rascunho foi preservado.',
          );
        }
        courses[course.id] = NeighborhoodCourse.fromMap(
          course.id,
          course.data()!,
        );
      }
      if (reservation != null &&
          (profile.data()?['terminalId'] != reservation.terminalId ||
              vehicle.data()?['terminalId'] != reservation.terminalId)) {
        throw StateError(
          'Motorista e caminhão precisam pertencer ao terminal da linha.',
        );
      }
      final oldId = profile.data()?['escalaAtualId'];
      if (reservation != null &&
          oldId is String &&
          oldId.isNotEmpty &&
          oldId != id) {
        throw StateError(
          'Cancele a atribuição anterior antes de ativar esta linha.',
        );
      }
      if (oldId is String && oldId.isNotEmpty && oldId != id) {
        final previous = await txn.get(db.collection('escalas').doc(oldId));
        if (previous.data()?['linhaId'] != null &&
            previous.data()?['status'] == 'Ativa') {
          throw StateError(
            'Cancele a linha anterior antes de substituir a escala.',
          );
        }
      }
      DocumentSnapshot<Map<String, dynamic>>? oldScale, oldVehicle;
      if (oldId is String && oldId.isNotEmpty && oldId != id) {
        oldScale = await txn.get(db.collection('escalas').doc(oldId));
        final oldVehicleId = oldScale.data()?['veiculoId'];
        if (oldVehicleId is String && oldVehicleId != scale.veiculoId) {
          oldVehicle = await txn.get(
            db.collection('veiculos').doc(oldVehicleId),
          );
        }
      }
      final reserved = vehicle.data()?['escalaAtualId'];
      if (reserved is String &&
          reserved.isNotEmpty &&
          reserved != oldId &&
          reserved != id) {
        final other = await txn.get(db.collection('escalas').doc(reserved));
        if (other.data()?['status'] == 'Ativa') {
          throw StateError('Veículo atribuído a outra escala ativa.');
        }
      }
      for (final name in {
        vehicle.data()!['nome'],
        if (oldVehicle != null) oldVehicle.data()?['nome'],
      }) {
        if (name is! String || name.isEmpty) {
          continue;
        }
        final active = await txn.get(
          db.collection('veiculos_ativos').doc(name),
        );
        if (active.exists && active.data()?['status'] != 'concluido') {
          throw StateError(
            'Finalize o acompanhamento atual do veículo antes de trocar a escala.',
          );
        }
      }
      final store = WeeklyReservationStore(db);
      final prepared = reservation == null
          ? null
          : await store.prepare(txn, reservation);
      final activeScale = ScheduleDefinition.fromMap(id, {
        ...doc.data()!,
        'status': 'Ativa',
      });
      final routes = activeScale.materializar(
        uid: scale.motoristaUid,
        veiculo: vehicle.data()!,
        percursos: courses,
      );
      if (oldScale?.exists == true &&
          oldScale!.data()?['motoristaUid'] == scale.motoristaUid) {
        txn.update(oldScale.reference, {'status': 'Cancelada'});
      }
      if (oldVehicle?.exists == true &&
          oldVehicle!.data()?['escalaAtualId'] == oldId) {
        txn.update(oldVehicle.reference, {
          'escalaAtualId': FieldValue.delete(),
        });
      }
      for (final route in routes) {
        txn.set(db.collection('rotas').doc(route.id), route.toMap());
      }
      if (prepared != null) store.write(txn, prepared);
      txn.update(ref, {
        'status': 'Ativa',
        'ativadoEm': FieldValue.serverTimestamp(),
      });
      txn.update(vehicleRef, {'escalaAtualId': id});
      audit(txn, 'escalas', id, 'atribuir', [
        'status',
        'veiculoId',
        'motoristaUid',
      ]);
      txn.update(profileRef, {'fonteEscalas': 'uid', 'escalaAtualId': id});
    });
  }
}
