import 'dart:convert';
import 'collection_route_model.dart';

String _texto(Map<String, dynamic> map, String key) {
  final value = map[key];
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('Campo obrigatório da escala: $key.');
  }
  return value;
}

String _id(Map<String, dynamic> map, String key) {
  final value = _texto(map, key);
  if (value.contains('/') || value == '.' || value == '..') {
    throw FormatException('Identificador inválido: $key.');
  }
  return value;
}

/// Cadastro do percurso, sem motorista, calendário ou caminhão.
class NeighborhoodCourse {
  final String id;
  final String bairro;
  final String tempoEstimado;
  final List<Map<String, dynamic>> pontos;
  NeighborhoodCourse._(this.id, this.bairro, this.tempoEstimado, this.pontos);
  factory NeighborhoodCourse.fromMap(String id, Map<String, dynamic> map) {
    final raw = map['pontos'] ?? jsonDecode(_texto(map, 'pontosJson'));
    if (raw is! List || raw.length < 2) {
      throw const FormatException('Percurso sem geometria válida.');
    }
    final pontos = raw.map((p) {
      if (p is! Map || p['latitude'] is! num || p['longitude'] is! num) {
        throw const FormatException('Coordenada inválida no percurso.');
      }
      final lat = (p['latitude'] as num).toDouble();
      final lng = (p['longitude'] as num).toDouble();
      if (!lat.isFinite || !lng.isFinite || lat.abs() > 90 || lng.abs() > 180) {
        throw const FormatException('Coordenada fora dos limites.');
      }
      return <String, dynamic>{
        'latitude': lat,
        'longitude': lng,
        'concluido': false,
      };
    }).toList();
    return NeighborhoodCourse._(
      id,
      _texto(map, 'bairro'),
      _texto(map, 'tempoEstimado'),
      List.unmodifiable(pontos),
    );
  }
}

class ScheduleStage {
  final String rotaId;
  final String percursoId;
  final int ordem;
  ScheduleStage._(this.rotaId, this.percursoId, this.ordem);
}

/// Atribuição administrativa separada da geometria; UID é obrigatório.
class ScheduleDefinition {
  final String id;
  final String motoristaUid;
  final String motorista;
  final String emailRegistro;
  final String veiculoId;
  final String identificadorExecucao;
  final String turno;
  final String status;
  final List<int> diasSemana;
  final DateTime? dataColeta;
  final bool horarioVariavel;
  final List<ScheduleStage> etapas;
  ScheduleDefinition._({
    required this.id,
    required this.motoristaUid,
    required this.motorista,
    required this.emailRegistro,
    required this.veiculoId,
    required this.identificadorExecucao,
    required this.turno,
    required this.status,
    required this.diasSemana,
    required this.dataColeta,
    required this.horarioVariavel,
    required this.etapas,
  });
  factory ScheduleDefinition.fromMap(String id, Map<String, dynamic> map) {
    final raw = map['etapas'] ?? jsonDecode(_texto(map, 'etapasJson'));
    if (raw is! List || raw.isEmpty || raw.length > 40) {
      throw const FormatException('Etapas da escala inválidas.');
    }
    final etapas = <ScheduleStage>[];
    final ids = <String>{};
    for (var i = 0; i < raw.length; i++) {
      if (raw[i] is! Map) throw const FormatException('Etapa inválida.');
      final e = Map<String, dynamic>.from(raw[i] as Map);
      if (e['ordem'] != i + 1) {
        throw const FormatException('Sequência inválida.');
      }
      final rota = _id(e, 'rotaId');
      if (!ids.add(rota)) throw const FormatException('Etapa duplicada.');
      etapas.add(ScheduleStage._(rota, _id(e, 'percursoId'), i + 1));
    }
    final motoristaUid = _id(map, 'motoristaUid');
    final status = _texto(map, 'status');
    if (!['Ativa', 'Cancelada', 'Rascunho'].contains(status)) {
      throw const FormatException('Status de escala inválido.');
    }
    final turno = _texto(map, 'turno');
    if (!['Manhã', 'Tarde', 'Noite'].contains(turno)) {
      throw const FormatException('Turno inválido.');
    }
    final calendario = CollectionRouteModel.fromMap({
      'diasSemana': map['diasSemana'],
      'dataColeta': map['dataColeta'],
      'turno': turno,
      'horarioVariavel': map['horarioVariavel'],
    });
    if (!calendario.recorrente && calendario.dataColeta == null) {
      throw const FormatException('Escala sem calendário.');
    }
    for (final entry in {
      'rotasIds': etapas.map((e) => e.rotaId).toList(),
      'percursosIds': etapas.map((e) => e.percursoId).toSet().toList(),
    }.entries) {
      final permitidos = map[entry.key];
      if (permitidos is! List ||
          permitidos.length != entry.value.length ||
          permitidos.toSet().length != permitidos.length ||
          !permitidos.toSet().containsAll(entry.value)) {
        throw const FormatException('Referências de escala inconsistentes.');
      }
    }
    return ScheduleDefinition._(
      id: id,
      motoristaUid: motoristaUid,
      motorista: _texto(map, 'motorista'),
      emailRegistro: _texto(map, 'emailRegistro'),
      veiculoId:
          map['veiculoId'] is String && (map['veiculoId'] as String).isNotEmpty
          ? _id(map, 'veiculoId')
          : '',
      identificadorExecucao:
          map['veiculoId'] is String && (map['veiculoId'] as String).isNotEmpty
          ? ''
          : _id(map, 'identificadorExecucao'),
      turno: turno,
      status: status,
      diasSemana: calendario.diasSemana,
      dataColeta: calendario.dataColeta,
      horarioVariavel: calendario.horarioVariavel,
      etapas: List.unmodifiable(etapas),
    );
  }
  List<CollectionRouteModel> materializar({
    required String uid,
    Map<String, dynamic>? veiculo,
    required Map<String, NeighborhoodCourse> percursos,
  }) {
    if (uid != motoristaUid) throw StateError('Escala de outra conta.');
    if (veiculoId.isNotEmpty && veiculo?['ativo'] != true) {
      throw const FormatException('Veículo indisponível para a escala.');
    }
    final nome = veiculoId.isEmpty
        ? identificadorExecucao
        : _texto(veiculo!, 'nome');
    return etapas.map((etapa) {
      final percurso = percursos[etapa.percursoId];
      if (percurso == null || percurso.id != etapa.percursoId) {
        throw const FormatException('Percurso da escala ausente.');
      }
      return CollectionRouteModel.fromMap({
        'id': etapa.rotaId,
        'escalaId': id,
        'ordemEtapa': etapa.ordem,
        'dia': 'Rota de hoje',
        'bairro': percurso.bairro,
        'tempoEstimado': percurso.tempoEstimado,
        'motorista': motorista,
        'motoristaUid': motoristaUid,
        'emailMotorista': emailRegistro,
        'veiculo': nome,
        'turno': turno,
        'status': status == 'Ativa' ? 'Pendente' : 'Cancelada',
        if (diasSemana.isNotEmpty) 'diasSemana': diasSemana,
        if (dataColeta != null)
          'dataColeta':
              '${dataColeta!.year.toString().padLeft(4, '0')}-${dataColeta!.month.toString().padLeft(2, '0')}-${dataColeta!.day.toString().padLeft(2, '0')}',
        'horarioVariavel': horarioVariavel,
        'pontos': percurso.pontos,
      });
    }).toList();
  }
}
