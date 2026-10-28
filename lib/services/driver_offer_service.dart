import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/driver_offer.dart';
import '../models/driver_shift_configuration.dart';
import 'truck_device_service.dart';

class DriverOfferException implements Exception {
  const DriverOfferException(this.message);
  final String message;
  @override
  String toString() => message;
}

class DriverOfferService {
  DriverOfferService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    DateTime Function()? now,
  }) : _customAuth = auth,
       _customFirestore = firestore,
       _now = now;

  final FirebaseAuth? _customAuth;
  final FirebaseFirestore? _customFirestore;
  final DateTime Function()? _now;
  FirebaseAuth get auth => _customAuth ?? FirebaseAuth.instance;
  FirebaseFirestore get db => _customFirestore ?? FirebaseFirestore.instance;
  DateTime get now => _now?.call() ?? DateTime.now();

  bool _available(
    Map<String, dynamic> scale,
    DriverShiftConfiguration config,
    DateTime instant,
  ) {
    final shift = config.byName(scale['turno']?.toString() ?? '');
    final days = (scale['diasSemana'] as List? ?? []).whereType<int>();
    if (shift == null || !days.contains(instant.weekday)) return false;
    final minute = instant.hour * 60 + instant.minute;
    return minute >= shift.startMinutes - shift.claimLeadMinutes &&
        minute < shift.endMinutes;
  }

  Future<List<DriverOffer>> listAvailable() async {
    final user = auth.currentUser;
    if (user == null) {
      throw const DriverOfferException(
        'Entre novamente na conta do motorista.',
      );
    }
    try {
      final profileDoc = await db.collection('usuarios').doc(user.uid).get();
      final configDoc = await db
          .collection('configuracao_administrativa')
          .doc('turnos_motoristas')
          .get();
      final profile = profileDoc.data();
      if (profile?['tipo'] != 'motorista' ||
          profile?['ativo'] == false ||
          profile?['arquivado'] == true) {
        throw const DriverOfferException('Cadastro de motorista indisponível.');
      }
      final terminalId = profile?['terminalId']?.toString() ?? '';
      if (terminalId.isEmpty) return const [];
      final configuration = DriverShiftConfiguration.fromMap(
        configDoc.data() ?? const <String, dynamic>{},
      );
      final instant = now;
      final snapshots = await Future.wait([
        db
            .collection('escalas')
            .where('terminalId', isEqualTo: terminalId)
            .where('modoAtribuicao', isEqualTo: 'reivindicacao')
            .where('status', isEqualTo: 'Disponível')
            .get(),
        db
            .collection('escalas')
            .where('terminalId', isEqualTo: terminalId)
            .where('modoAtribuicao', isEqualTo: 'reivindicacao')
            .where('status', isEqualTo: 'Ativa')
            .get(),
      ]);
      return snapshots
          .expand((snapshot) => snapshot.docs)
          .where(
            (doc) =>
                doc.data()['modoAtribuicao'] == 'reivindicacao' &&
                (doc.data()['status'] == 'Disponível' ||
                    (doc.data()['reivindicadaAte'] is Timestamp &&
                        (doc.data()['reivindicadaAte'] as Timestamp)
                            .toDate()
                            .isBefore(instant))) &&
                _available(doc.data(), configuration, instant),
          )
          .map((doc) {
            final data = doc.data();
            final shift = configuration.byName(data['turno'].toString())!;
            return DriverOffer.fromMap({
              'id': doc.id,
              'linhaId': data['linhaId'] ?? '',
              'linhaNome':
                  data['linhaNome'] ??
                  (data['bairrosSequencia'] as List? ?? []).join(' → '),
              'turno': data['turno'],
              'inicio': shift.start,
              'fim': shift.end,
              'bairros': data['bairrosSequencia'] ?? const [],
              'etapas': (data['etapas'] as List? ?? []).length,
            });
          })
          .toList();
    } on DriverOfferException {
      rethrow;
    } catch (_) {
      throw const DriverOfferException(
        'Não foi possível consultar as escalas disponíveis.',
      );
    }
  }

  Future<void> claim(String offerId) async {
    final user = auth.currentUser;
    if (user == null || offerId.isEmpty || offerId.contains('/')) {
      throw const DriverOfferException(
        'Entre novamente na conta do motorista.',
      );
    }
    final instant = now;
    final binding = await TruckDeviceService(
      firestore: db,
      auth: auth,
    ).current();
    if (binding == null) {
      throw const DriverOfferException(
        'Identifique este caminhão antes de escolher um percurso.',
      );
    }
    try {
      await db.runTransaction((tx) async {
        final profileRef = db.collection('usuarios').doc(user.uid);
        final scaleRef = db.collection('escalas').doc(offerId);
        final configRef = db
            .collection('configuracao_administrativa')
            .doc('turnos_motoristas');
        final profileDoc = await tx.get(profileRef);
        final scaleDoc = await tx.get(scaleRef);
        final configDoc = await tx.get(configRef);
        final executionLock = await tx.get(
          db.doc('escalas/$offerId/controle/execucao'),
        );
        if (executionLock.exists &&
            executionLock.data()?['status'] != 'concluido') {
          throw const DriverOfferException(
            'Esta escala tem uma coleta em andamento ou pausada. Aguarde o encerramento.',
          );
        }
        final profile = profileDoc.data();
        final scale = scaleDoc.data();
        final configuration = DriverShiftConfiguration.fromMap(
          configDoc.data() ?? const <String, dynamic>{},
        );
        if (!profileDoc.exists ||
            profile?['tipo'] != 'motorista' ||
            profile?['ativo'] == false ||
            profile?['arquivado'] == true ||
            !scaleDoc.exists ||
            !(scale?['status'] == 'Disponível' ||
                (scale?['status'] == 'Ativa' &&
                    scale?['reivindicadaAte'] is Timestamp &&
                    (scale?['reivindicadaAte'] as Timestamp).toDate().isBefore(
                      instant,
                    ))) ||
            scale?['modoAtribuicao'] != 'reivindicacao' ||
            scale?['terminalId'] != profile?['terminalId'] ||
            !_available(scale!, configuration, instant)) {
          throw const DriverOfferException(
            'Esta escala não está mais disponível.',
          );
        }
        final currentId = profile?['escalaAtualId']?.toString() ?? '';
        if (currentId.isNotEmpty && currentId != offerId) {
          final current = await tx.get(db.collection('escalas').doc(currentId));
          final currentExecution = await tx.get(
            db.doc('escalas/$currentId/controle/execucao'),
          );
          if (currentExecution.exists &&
              currentExecution.data()?['status'] != 'concluido') {
            throw const DriverOfferException(
              'Retome e encerre sua coleta anterior antes de assumir outra escala.',
            );
          }
          final expiry = current.data()?['reivindicadaAte'];
          if (current.data()?['status'] == 'Ativa' &&
              current.data()?['motoristaUid'] == user.uid &&
              (expiry is! Timestamp || !expiry.toDate().isBefore(instant))) {
            throw const DriverOfferException(
              'Conclua sua escala atual antes de assumir outra.',
            );
          }
        }
        final stages = (scale['etapas'] as List? ?? [])
            .whereType<Map>()
            .map((value) => Map<String, dynamic>.from(value))
            .toList();
        if (stages.isEmpty || stages.length > 40) {
          throw const DriverOfferException('A escala precisa ser revisada.');
        }
        final courses = <DocumentSnapshot<Map<String, dynamic>>>[];
        for (final stage in stages) {
          courses.add(
            await tx.get(
              db.collection('percursos').doc(stage['percursoId'].toString()),
            ),
          );
        }
        if (courses.any(
          (doc) =>
              !doc.exists ||
              doc.data()?['arquivado'] == true ||
              doc.data()?['liberadoOperacao'] != true,
        )) {
          throw const DriverOfferException('Há percurso sem liberação.');
        }
        final random = Random.secure();
        final executionId =
            'EXEC-${List.generate(8, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join().toUpperCase()}';
        final shift = configuration.byName(scale['turno'].toString())!;
        final expiresAt = DateTime(
          instant.year,
          instant.month,
          instant.day,
        ).add(Duration(minutes: shift.endMinutes));
        final name = profile?['nome']?.toString() ?? 'Motorista';
        final email = user.email ?? '';
        for (var index = 0; index < stages.length; index++) {
          final stage = stages[index];
          final course = courses[index].data()!;
          tx.set(db.collection('rotas').doc(stage['rotaId'].toString()), {
            'id': stage['rotaId'],
            'escalaId': offerId,
            'ordemEtapa': index + 1,
            'dia': 'Rota de hoje',
            'bairro': course['bairro'],
            'tempoEstimado': course['tempoEstimado'],
            'motorista': name,
            'emailMotorista': email,
            'veiculo': executionId,
            'turno': scale['turno'],
            'status': 'Pendente',
            'motoristaUid': user.uid,
            'diasSemana': scale['diasSemana'],
            'horarioVariavel': true,
            'pontos': course['pontos'],
          });
        }
        tx.update(scaleRef, {
          'status': 'Ativa',
          'motoristaUid': user.uid,
          'motorista': name,
          'emailRegistro': email,
          'veiculoId': '',
          'identificadorExecucao': executionId,
          'reivindicadaEm': FieldValue.serverTimestamp(),
          'reivindicadaAte': Timestamp.fromDate(expiresAt),
        });
        tx.update(profileRef, {
          'escalaAtualId': offerId,
          'atualizadoEm': FieldValue.serverTimestamp(),
        });
        tx.set(db.collection('auditoria_administrativa').doc(), {
          'autorUid': user.uid,
          'cadastro': 'escalas',
          'recursoId': offerId,
          'acao': 'reivindicar',
          'campos': ['status', 'motoristaUid', 'identificadorExecucao'],
          'criadoEm': FieldValue.serverTimestamp(),
        });
      });
    } on DriverOfferException {
      rethrow;
    } catch (_) {
      throw const DriverOfferException(
        'A escala mudou ou foi escolhida por outro motorista.',
      );
    }
  }
}
