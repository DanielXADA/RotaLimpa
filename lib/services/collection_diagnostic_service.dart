import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/collection_diagnostic.dart';

class ResidentDiagnosticReport {
  const ResidentDiagnosticReport(this.name, this.checkedAt, this.lines);
  final String name;
  final DateTime checkedAt;
  final List<CollectionDiagnostic> lines;
}

/// Consulta administrativa explícita e somente leitura. Não confirma entrega de avisos.
class CollectionDiagnosticService {
  CollectionDiagnosticService({FirebaseFirestore? firestore})
    : db = firestore ?? FirebaseFirestore.instance;
  final FirebaseFirestore db;

  Future<Map<String, dynamic>?> read(String collection, Object? id) async {
    if (id is! String || id.isEmpty || id.length > 128 || id.contains('/')) {
      return null;
    }
    final doc = await db
        .collection(collection)
        .doc(id)
        .get(const GetOptions(source: Source.server));
    return doc.data();
  }

  Future<ResidentDiagnosticReport> inspect(String email) async {
    final normalized = email.trim().toLowerCase();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(normalized)) {
      throw const FormatException('Informe o e-mail completo do morador.');
    }
    final users = await db
        .collection('usuarios')
        .where('email', isEqualTo: normalized)
        .limit(2)
        .get(const GetOptions(source: Source.server));
    if (users.docs.length != 1) {
      throw const FormatException(
        'Não foi encontrado um cadastro único com esse e-mail. Confira o cadastro.',
      );
    }
    final user = users.docs.single;
    final profile = user.data();
    if (!['cidadao', 'morador'].contains(profile['tipo']) ||
        profile['ativo'] == false ||
        profile['arquivado'] == true) {
      throw const FormatException(
        'O cadastro precisa ser de um morador ativo.',
      );
    }
    final binding = await read('vinculos_moradores', user.id) ?? {};
    final entries = CollectionDiagnostic.map(binding['atendimentos']);
    if (entries.isEmpty && binding['configuracao'] is Map) {
      final cfg = CollectionDiagnostic.map(binding['configuracao']);
      final id = cfg['rotaId'];
      if (id is String && id.isNotEmpty) {
        entries[id] = {
          'configuracao': cfg,
          'passagensIds': [binding['passagemId']],
        };
      }
    }
    if (entries.length > 20) {
      throw const FormatException(
        'Há mais de 20 vínculos neste cadastro. Revise as associações antes de consultar.',
      );
    }
    final lines = <CollectionDiagnostic>[];
    for (final entry in entries.entries) {
      final value = CollectionDiagnostic.map(entry.value);
      final cfg = CollectionDiagnostic.map(value['configuracao']);
      final docs = await Future.wait([
        read('vinculos_acompanhamento', entry.key),
        read('programacao_pontos', entry.key),
        read('escalas', cfg['escalaId']),
        read('execucoes_coleta', entry.key),
        read('acompanhamento_publico', entry.key),
      ]);
      final vehicle = await read('veiculos', docs[2]?['veiculoId']);
      lines.add(
        CollectionDiagnostic.evaluate(
          uid: user.id,
          routeId: entry.key,
          profile: profile,
          binding: binding,
          entry: value,
          liveLink: docs[0],
          program: docs[1],
          scale: docs[2],
          vehicle: vehicle,
          execution: docs[3],
          telemetry: docs[4],
          now: DateTime.now(),
        ),
      );
    }
    if (lines.isEmpty) {
      final point = CollectionDiagnostic.map(
        CollectionDiagnostic.map(profile['endereco'])['pontoColeta'],
      );
      lines.add(
        CollectionDiagnostic('Atendimento do morador', [
          DiagnosticCheck(
            'Ponto de coleta',
            CollectionDiagnostic.validPoint(point)
                ? DiagnosticStatus.ok
                : DiagnosticStatus.blocked,
            CollectionDiagnostic.validPoint(point)
                ? 'Ponto salvo no cadastro.'
                : 'O morador precisa salvar seu ponto de coleta.',
          ),
          const DiagnosticCheck(
            'Associação às linhas',
            DiagnosticStatus.blocked,
            'Nenhuma linha associada. Abra Percursos e testes, revise a cobertura e aprove a associação para este morador.',
          ),
        ]),
      );
    }
    return ResidentDiagnosticReport(
      profile['nome']?.toString() ?? 'Morador',
      DateTime.now(),
      List.unmodifiable(lines),
    );
  }
}
