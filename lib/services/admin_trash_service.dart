import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/saved_driver_access.dart';
import 'admin_management_service.dart';
import 'driver_credential_account.dart';

/// Exclusão física em etapas retomáveis. O diário contém somente identificadores,
/// nunca senha, QR ou uma cópia do cadastro pessoal.
class AdminTrashService {
  AdminTrashService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    DriverCredentialAccount? account,
  }) : db = firestore ?? FirebaseFirestore.instance,
       auth = auth ?? FirebaseAuth.instance,
       account = account ?? DriverCredentialAccount();
  final FirebaseFirestore db;
  final FirebaseAuth auth;
  final DriverCredentialAccount account;
  static String key(String collection, String id) {
    if (!adminManagedCollections.contains(collection) ||
        id.isEmpty ||
        id.length > 128 ||
        id.contains('/')) {
      throw StateError('Cadastro não suportado pela Lixeira.');
    }
    return '${collection}__$id';
  }

  Future<String> actor() async {
    final user = auth.currentUser,
        token = await auth.currentUser?.getIdTokenResult();
    final age = token?.authTime == null
        ? null
        : DateTime.now().difference(token!.authTime!);
    if (user == null ||
        token?.claims?['admin'] != true ||
        age == null ||
        age.isNegative ||
        age > const Duration(minutes: 5)) {
      throw StateError('Confirme novamente sua senha administrativa.');
    }
    return user.uid;
  }

  DocumentReference<Map<String, dynamic>> journal(String c, String id) =>
      db.collection('exclusoes_administrativas').doc(key(c, id));

  Future<void> checkDependencies(
    String c,
    String id,
    Map<String, dynamic> data,
  ) async {
    final scales = await db
        .collection('escalas')
        .get(const GetOptions(source: Source.server));
    if (c != 'escalas' &&
        scales.docs.any(
          (d) => switch (c) {
            'usuarios' => d.data()['motoristaUid'] == id,
            'veiculos' => d.data()['veiculoId'] == id,
            'percursos' => (d.data()['percursosIds'] as List? ?? []).contains(
              id,
            ),
            _ => false,
          },
        )) {
      throw StateError(
        'Há escala vinculada a este cadastro. Altere ou exclua definitivamente essa escala primeiro.',
      );
    }
    if (c == 'percursos') {
      final lines = await db
          .collection('linhas')
          .where('percursosIds', arrayContains: id)
          .get(const GetOptions(source: Source.server));
      if (lines.docs.isNotEmpty) {
        throw StateError(
          'Remova este percurso das linhas que ainda o utilizam antes de excluí-lo definitivamente.',
        );
      }
    }
    if (c == 'veiculos' && (data['aparelhoId'] ?? '') != '') {
      throw StateError(
        'Revogue o vínculo do aparelho antes de excluir o caminhão.',
      );
    }
    if (c == 'escalas') {
      final lock = await db
          .collection('escalas')
          .doc(id)
          .collection('controle')
          .doc('execucao')
          .get(const GetOptions(source: Source.server));
      if (lock.exists && lock.data()?['status'] != 'concluido') {
        throw StateError(
          'Encerre a coleta, inclusive se pausada, antes de excluir a escala.',
        );
      }
    }
    if (c == 'usuarios' || c == 'veiculos') {
      final tracking = await db
          .collection('veiculos_ativos')
          .get(const GetOptions(source: Source.server));
      if (tracking.docs.any(
        (d) =>
            d.data()['status'] != 'concluido' &&
            (c == 'usuarios'
                ? d.data()['motoristaUid'] == id ||
                      d.data()['motoristaEmail'] == data['email']
                : d.data()['veiculoId'] == data['nome']),
      )) {
        throw StateError(
          'Existe acompanhamento em andamento. Encerre a coleta antes de excluir.',
        );
      }
    }
  }

  Future<void> permanentlyDelete(String c, String id) async {
    final author = await actor();
    final root = db.collection(c).doc(id), job = journal(c, id);
    var document = await root.get(const GetOptions(source: Source.server));
    var progress = await job.get(const GetOptions(source: Source.server));
    if (!document.exists && progress.data()?['fase'] == 'concluida') return;
    final data = document.data();
    if (data == null || data['arquivado'] != true) {
      throw StateError(
        'Envie o cadastro à Lixeira antes da exclusão definitiva.',
      );
    }
    if (c == 'usuarios' && (data['tipo'] != 'motorista' || id == author)) {
      throw StateError(
        'Somente cadastros de motoristas podem ser excluídos aqui.',
      );
    }
    await checkDependencies(c, id, data);
    SavedDriverAccess? credential;
    if (c == 'usuarios') {
      final saved = await db
          .collection('credenciais_motoristas')
          .doc(id)
          .get(const GetOptions(source: Source.server));
      if (!saved.exists) {
        throw StateError(
          'Esta conta antiga precisa de recuperação assistida das credenciais antes da exclusão do login. O cadastro continua na Lixeira.',
        );
      }
      credential = SavedDriverAccess.fromMap(id, saved.data()!);
      if (credential.pending != null || data['credencialEmAtualizacao'] == true) {
        throw StateError(
          'Conclua a renovação da credencial antes da exclusão definitiva.',
        );
      }
    }
    await db.runTransaction((tx) async {
      final current = await tx.get(root), pending = await tx.get(job);
      if (c == 'usuarios') {
        final saved = await tx.get(db.collection('credenciais_motoristas').doc(id));
        if (saved.data()?['versao'] != credential!.version ||
            saved.data()?['senha'] != credential.password ||
            saved.data()?['loginId'] != credential.id ||
            saved.data()?['emailAuth'] != credential.email ||
            current.data()?['email'] != credential.email ||
            current.data()?['loginId'] != credential.id) {
          throw StateError('A credencial mudou. Reabra a Lixeira antes de continuar.');
        }
      }
      if (!current.exists || current.data()?['arquivado'] != true) {
        throw StateError('O cadastro mudou. Reabra a Lixeira.');
      }
      if (c == 'usuarios' && current.data()?['tipo'] != 'motorista') {
        throw StateError('Cadastro de motorista inválido.');
      }
      if (!pending.exists || pending.data()?['fase'] == 'concluida') {
        tx.set(job, {
          'colecao': c,
          'recursoId': id,
          'operacaoId': db.collection('auditoria_administrativa').doc().id,
          'autorUid': author,
          'fase': 'preparada',
          'criadoEm': FieldValue.serverTimestamp(),
          'atualizadoEm': FieldValue.serverTimestamp(),
        });
      }
    });
    // A partir daqui as regras impedem restauração e edição concorrentes.
    await checkDependencies(c, id, data);
    progress = await job.get(const GetOptions(source: Source.server));
    final operation = progress.data()!['operacaoId'];
    if (c == 'usuarios' && progress.data()?['fase'] != 'auth_excluido') {
      try {
        await account.erase(id, credential!.email, credential.password);
      } catch (_) {
        throw StateError(
          'Não foi possível confirmar a exclusão do login. O cadastro permanece na Lixeira, com exclusão pendente. Solicite recuperação assistida antes de restaurar ou continuar.',
        );
      }
      await db.runTransaction((tx) async {
        final pending = await tx.get(job);
        if (pending.data()?['operacaoId'] != operation) throw StateError('A exclusão mudou. Solicite conferência administrativa.');
        if (pending.data()?['fase'] == 'auth_excluido') return;
        tx.update(job, {'fase': 'auth_excluido', 'atualizadoEm': FieldValue.serverTimestamp()});
      });
    }
    await actor();
    final cleanup = <DocumentReference<Map<String, dynamic>>>[];
    final aliasMarkers = <DocumentReference<Map<String, dynamic>>>[];
    if (c == 'usuarios') {
      final aliases = await db
          .collection('acessos_motoristas')
          .where('emailAuth', isEqualTo: credential!.email)
          .get(const GetOptions(source: Source.server));
      for (final alias in aliases.docs) {
        final marker = db.collection('exclusoes_aliases').doc(alias.id);
        await marker.set({
          'motoristaUid': id,
          'operacaoId': progress.data()!['operacaoId'],
        });
        cleanup.add(alias.reference);
      }
      final markers = await db
          .collection('exclusoes_aliases')
          .where('motoristaUid', isEqualTo: id)
          .get(const GetOptions(source: Source.server));
      aliasMarkers.addAll(markers.docs.map((d) => d.reference));
      for (final child in ['historico_rotas', 'preferencias']) {
        cleanup.addAll(
          (await root
                  .collection(child)
                  .get(const GetOptions(source: Source.server)))
              .docs
              .map((d) => d.reference),
        );
      }
      final reservation = db
          .collection('reservas_semanais')
          .doc('motorista_$id');
      final reserved = await reservation.get(
        const GetOptions(source: Source.server),
      );
      if (reserved.exists) {
        if ((reserved.data()?['ocupacoes'] as Map? ?? {}).isNotEmpty) {
          throw StateError(
            'Ainda há reserva semanal. Revise as escalas antes de continuar.',
          );
        }
        cleanup.add(reservation);
      }
    }
    if (c == 'veiculos') {
      final devices = await db
          .collection('aparelhos_caminhoes')
          .where('caminhaoId', isEqualTo: id)
          .get(const GetOptions(source: Source.server));
      if (devices.docs.any((d) => d.data()['ativo'] == true)) {
        throw StateError(
          'Revogue todos os vínculos ativos antes de continuar.',
        );
      }
      cleanup.addAll(devices.docs.map((d) => d.reference));
      final operation = db.collection('caminhoes_operacao').doc(id);
      final lock = await operation.get(const GetOptions(source: Source.server));
      if (lock.exists) {
        if (lock.data()?['status'] != 'concluido') {
          throw StateError('O caminhão ainda está em operação.');
        }
        cleanup.add(operation);
      }
      final reservation = db.collection('reservas_semanais').doc('veiculo_$id');
      final reserved = await reservation.get(
        const GetOptions(source: Source.server),
      );
      if (reserved.exists) {
        if ((reserved.data()?['ocupacoes'] as Map? ?? {}).isNotEmpty) {
          throw StateError('Ainda há reserva semanal para este caminhão.');
        }
        cleanup.add(reservation);
      }
    }
    if (c == 'escalas') {
      final routes = await db
          .collection('rotas')
          .where('escalaId', isEqualTo: id)
          .get(const GetOptions(source: Source.server));
      cleanup.addAll(routes.docs.map((d) => d.reference));
      cleanup.addAll(
        (await root
                .collection('controle')
                .get(const GetOptions(source: Source.server)))
            .docs
            .map((d) => d.reference),
      );
    }
    if (c == 'percursos') {
      final tests = await db
          .collection('testes_proximidade')
          .where('percursoId', isEqualTo: id)
          .get(const GetOptions(source: Source.server));
      if (tests.docs.any((d) => !['pausado','concluido'].contains(d.data()['status']))) {
        throw StateError('Pause ou finalize a simulação antes de continuar.');
      }
      cleanup.addAll(tests.docs.map((d) => d.reference));
    }
    // Lotes pequenos respeitam os limites de avaliação de acesso das regras.
    for (var i = 0; i < cleanup.length; i += 8) {
      await actor();
      await db.runTransaction((tx) async {
        final pending = await tx.get(job);
        if (pending.data()?['operacaoId'] != operation || pending.data()?['fase'] == 'concluida') throw StateError('A exclusão mudou. Atualize a Lixeira.');
        for (final ref in cleanup.skip(i).take(8)) { tx.delete(ref); }
      });
    }
    if (aliasMarkers.length > 350) {
      throw StateError(
        'Há muitos acessos antigos. Solicite conclusão assistida desta exclusão.',
      );
    }
    await db.runTransaction((tx) async {
      final current = await tx.get(root), pending = await tx.get(job);
      if (!current.exists && pending.data()?['fase'] == 'concluida') return;
      if (pending.data()?['operacaoId'] != operation) throw StateError('A exclusão mudou. Atualize a Lixeira.');
      if (current.data()?['arquivado'] != true ||
          (c == 'usuarios' && pending.data()?['fase'] != 'auth_excluido')) {
        throw StateError('A exclusão precisa ser retomada pela Lixeira.');
      }
      if (c == 'usuarios') {
        tx.delete(db.collection('credenciais_motoristas').doc(id));
      }
      for (final marker in aliasMarkers) {
        tx.delete(marker);
      }
      tx.delete(root);
      tx.update(job, {
        'fase': 'concluida',
        'atualizadoEm': FieldValue.serverTimestamp(),
      });
      tx.set(db.collection('auditoria_administrativa').doc(), {
        'autorUid': author,
        'cadastro': c,
        'recursoId': id,
        'acao': 'excluir_definitivo',
        'campos': ['cadastro'],
        'criadoEm': FieldValue.serverTimestamp(),
      });
    });
  }
}
