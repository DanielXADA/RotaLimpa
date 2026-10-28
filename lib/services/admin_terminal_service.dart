import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/collection_terminal.dart';

/// Primeira etapa: cadastros da administração geral. Não migra escalas.
class AdminTerminalService {
  AdminTerminalService({FirebaseFirestore? firestore, this.actorUid})
    : db = firestore ?? FirebaseFirestore.instance;
  final FirebaseFirestore db;
  final String? actorUid;
  Future<bool> enabled() async =>
      (await db
              .doc('configuracao_administrativa/terminais')
              .get(const GetOptions(source: Source.server)))
          .data()?['versao'] ==
      1;

  Future<void> saveTerminal(CollectionTerminal terminal, {bool edit = false}) =>
      _save('terminais', terminal.id, terminal.toMap(), edit: edit);
  Future<void> saveLine(CollectionLine line, {bool edit = false}) =>
      _save('linhas', line.id, line.toMap(), edit: edit);

  /// Vincula cadastros existentes sem modificar a escala ou o calendário.
  /// Transferências entre terminais precisam de revisão específica.
  Future<void> bindResources({
    required String terminalId,
    required String driverId,
    required String vehicleId,
  }) async {
    CollectionTerminal(name: terminalId, code: terminalId);
    if ([
      driverId,
      vehicleId,
    ].any((id) => id.isEmpty || id.contains('/') || id == '.' || id == '..')) {
      throw const FormatException('Escolha motorista e caminhão.');
    }
    final actor = actorUid ?? FirebaseAuth.instance.currentUser?.uid;
    if (actor == null) throw StateError('Entre com sua conta administrativa.');
    await db.runTransaction((tx) async {
      final terminal = await tx.get(db.collection('terminais').doc(terminalId));
      final driverRef = db.collection('usuarios').doc(driverId);
      final vehicleRef = db.collection('veiculos').doc(vehicleId);
      final driver = await tx.get(driverRef);
      final vehicle = await tx.get(vehicleRef);
      if (terminal.data()?['ativo'] != true ||
          driver.data()?['tipo'] != 'motorista' ||
          driver.data()?['ativo'] == false ||
          driver.data()?['arquivado'] == true ||
          vehicle.data()?['ativo'] != true ||
          vehicle.data()?['arquivado'] == true) {
        throw StateError('Terminal, motorista ou caminhão indisponível.');
      }
      for (final data in [driver.data()!, vehicle.data()!]) {
        final bound = data['terminalId'];
        if (bound != null && bound != '' && bound != terminalId) {
          throw StateError(
            'Um cadastro já pertence a outro terminal. Revise a transferência separadamente.',
          );
        }
      }
      final driverScale = driver.data()?['escalaAtualId'] ?? '';
      final vehicleScale = vehicle.data()?['escalaAtualId'] ?? '';
      if (driverScale != vehicleScale) {
        throw StateError(
          'Motorista e caminhão têm atribuições diferentes. Revise as escalas antes de vincular.',
        );
      }
      if (driverScale != '') {
        if (driverScale is! String || driverScale.contains('/')) {
          throw StateError('Identificador da escala inválido.');
        }
        final scale = await tx.get(db.collection('escalas').doc(driverScale));
        if (!scale.exists ||
            scale.data()?['motoristaUid'] != driverId ||
            scale.data()?['veiculoId'] != vehicleId ||
            (scale.data()?['terminalId'] != null &&
                scale.data()?['terminalId'] != terminalId)) {
          throw StateError('A escala atual precisa de revisão.');
        }
      }
      final name = vehicle.data()?['nome'];
      if (name is! String || name.isEmpty || name.contains('/')) {
        throw StateError(
          'Identificador de acompanhamento do caminhão inválido.',
        );
      }
      final tracking = await tx.get(db.collection('veiculos_ativos').doc(name));
      if (tracking.exists && tracking.data()?['status'] != 'concluido') {
        throw StateError(
          'Finalize o acompanhamento do caminhão antes de vincular ao terminal.',
        );
      }
      for (final ref in [driverRef, vehicleRef]) {
        tx.update(ref, {
          'terminalId': terminalId,
          'atualizadoEm': FieldValue.serverTimestamp(),
        });
        tx.set(db.collection('auditoria_administrativa').doc(), {
          'autorUid': actor,
          'cadastro': ref == driverRef ? 'usuarios' : 'veiculos',
          'recursoId': ref.id,
          'acao': 'editar',
          'campos': ['terminalId'],
          'criadoEm': FieldValue.serverTimestamp(),
        });
      }
    });
  }

  Future<void> _save(
    String collection,
    String id,
    Map<String, dynamic> data, {
    required bool edit,
  }) async {
    final actor = actorUid ?? FirebaseAuth.instance.currentUser?.uid;
    if (actor == null) throw StateError('Entre com sua conta administrativa.');
    await db.runTransaction((tx) async {
      final policy = await tx.get(
        db.doc('configuracao_administrativa/terminais'),
      );
      if (policy.data()?['versao'] != 1) {
        throw StateError('Cadastro de terminais pendente de ativação.');
      }
      final ref = db.collection(collection).doc(id);
      final current = await tx.get(ref);
      if (current.exists != edit) {
        throw StateError(
          edit
              ? 'Cadastro não encontrado. Atualize a página.'
              : 'Esse código já foi cadastrado. Escolha outro código.',
        );
      }
      if (collection == 'linhas') {
        final terminal = await tx.get(
          db.collection('terminais').doc(data['terminalId'] as String),
        );
        if (terminal.data()?['ativo'] != true) {
          throw StateError('Terminal indisponível.');
        }
        for (final courseId in data['percursosIds'] as List<String>) {
          final course = await tx.get(db.collection('percursos').doc(courseId));
          if (!course.exists || course.data()?['arquivado'] == true) {
            throw StateError(
              'Um percurso está indisponível. Atualize os cadastros.',
            );
          }
        }
      }
      final patch = {
        ...data,
        if (!edit) 'criadoEm': FieldValue.serverTimestamp(),
        'atualizadoEm': FieldValue.serverTimestamp(),
      };
      if (edit) {
        tx.update(ref, patch);
      } else {
        tx.set(ref, patch);
      }
      tx.set(db.collection('auditoria_administrativa').doc(), {
        'autorUid': actor,
        'cadastro': collection,
        'recursoId': id,
        'acao': edit ? 'editar' : 'cadastrar',
        'campos': data.keys.toList(),
        'criadoEm': FieldValue.serverTimestamp(),
      });
    });
  }
}
