import 'route_point_model.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class CollectionRouteModel {
  final String id;
  final String? escalaId;
  final int? ordemEtapa;
  final String dia;
  final String bairro;
  final String tempoEstimado;
  final String motorista;
  final String emailMotorista;
  final String veiculo;
  final String turno;
  final String status;
  final DateTime? dataColeta;
  final String? motoristaUid;
  final bool horarioVariavel;

  /// ISO: segunda=1, domingo=7. Vazio mantém o cadastro antigo.
  final List<int> diasSemana;
  bool get recorrente => diasSemana.isNotEmpty;
  final List<RoutePointModel> pontos;

  const CollectionRouteModel({
    required this.id,
    this.escalaId,
    this.ordemEtapa,
    required this.dia,
    required this.bairro,
    required this.tempoEstimado,
    required this.motorista,
    required this.emailMotorista,
    required this.veiculo,
    required this.turno,
    this.status = 'Pendente',
    this.dataColeta,
    this.motoristaUid,
    this.horarioVariavel = false,
    this.diasSemana = const [],
    this.pontos = const [],
  });

  bool pertenceAoMotorista(String email, {String? uid}) => motoristaUid != null
      ? uid != null && uid.isNotEmpty && motoristaUid == uid
      : email.trim().isNotEmpty &&
            emailMotorista.trim().toLowerCase() == email.trim().toLowerCase();

  bool disponivelEm(DateTime data) {
    final atual = status.trim().toLowerCase();
    if ([
      'cancelada',
      'cancelado',
      'concluída',
      'concluida',
      'concluído',
      'concluido',
    ].contains(atual)) {
      return false;
    }
    if (recorrente) return diasSemana.contains(data.weekday);
    return dataColeta == null ||
        (dataColeta!.year == data.year &&
            dataColeta!.month == data.month &&
            dataColeta!.day == data.day);
  }

  bool naSemanaDe(DateTime data) {
    if (recorrente || dataColeta == null) return true;
    final hoje = DateTime(data.year, data.month, data.day);
    final inicio = hoje.subtract(Duration(days: hoje.weekday - 1));
    final dia = DateTime(dataColeta!.year, dataColeta!.month, dataColeta!.day);
    return !dia.isBefore(inicio) &&
        dia.isBefore(inicio.add(const Duration(days: 7)));
  }

  String get descricaoData {
    if (recorrente) {
      return diasSemanaOrdenados.map((d) => nomesDias[d - 1]).join(', ');
    }
    if (dataColeta == null) return 'Sem data definida';
    final data = dataColeta!;
    return '${data.day.toString().padLeft(2, '0')}/${data.month.toString().padLeft(2, '0')}/${data.year}';
  }

  static const nomesDias = [
    'Segunda',
    'Terça',
    'Quarta',
    'Quinta',
    'Sexta',
    'Sábado',
    'Domingo',
  ];
  List<int> get diasSemanaOrdenados => List.of(diasSemana)..sort();
  List<DateTime> ocorrenciasNaSemana(DateTime data) {
    if (!recorrente) return dataColeta == null ? [] : [dataColeta!];
    final dia = DateTime(data.year, data.month, data.day);
    final inicio = dia.subtract(Duration(days: dia.weekday - 1));
    return diasSemanaOrdenados
        .map((d) => inicio.add(Duration(days: d - 1)))
        .toList();
  }

  int get ordemTurno => switch (turno.trim().toLowerCase()) {
    'manhã' || 'manha' => 0,
    'tarde' => 1,
    'noite' => 2,
    _ => 3,
  };
  static List<int> _lerDias(dynamic value) {
    if (value == null) return const [];
    if (value is! List ||
        value.isEmpty ||
        value.any((d) => d is! int || d < 1 || d > 7) ||
        value.toSet().length != value.length) {
      throw const FormatException('Dias da semana inválidos.');
    }
    return List<int>.unmodifiable(List<int>.from(value)..sort());
  }

  static DateTime? _lerData(dynamic valor) {
    if (valor == null) return null;
    if (valor is Timestamp) return valor.toDate();
    if (valor is DateTime) return valor;
    final texto = valor.toString();
    final data = DateTime.tryParse(texto);
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(texto) ||
        data == null ||
        data.year != int.parse(texto.substring(0, 4)) ||
        data.month != int.parse(texto.substring(5, 7)) ||
        data.day != int.parse(texto.substring(8, 10))) {
      throw const FormatException('Data da coleta inválida.');
    }
    return data;
  }

  bool get possuiPontosFixos => pontos.isNotEmpty;

  /// Calendário e UID não alteram a geometria/progresso já salvo.
  Map<String, dynamic> toAssignmentMap() => toMap()
    ..remove('escalaId')
    ..remove('ordemEtapa')
    ..remove('motoristaUid')
    ..remove('diasSemana')
    ..remove('horarioVariavel');

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      if (escalaId != null) 'escalaId': escalaId,
      if (ordemEtapa != null) 'ordemEtapa': ordemEtapa,
      'dia': dia,
      'bairro': bairro,
      'tempoEstimado': tempoEstimado,
      'motorista': motorista,
      'emailMotorista': emailMotorista,
      'veiculo': veiculo,
      'turno': turno,
      'status': status,
      if (motoristaUid != null) 'motoristaUid': motoristaUid,
      if (horarioVariavel) 'horarioVariavel': true,
      if (recorrente) 'diasSemana': diasSemanaOrdenados,
      if (dataColeta != null)
        'dataColeta':
            '${dataColeta!.year.toString().padLeft(4, '0')}-${dataColeta!.month.toString().padLeft(2, '0')}-${dataColeta!.day.toString().padLeft(2, '0')}',
      'pontos': pontos.map((ponto) => ponto.toMap()).toList(),
    };
  }

  factory CollectionRouteModel.fromMap(Map<String, dynamic> map) {
    final escala = map['escalaId'];
    final ordem = map['ordemEtapa'];
    if ((escala != null && (escala is! String || escala.trim().isEmpty)) ||
        (ordem != null && (ordem is! int || ordem < 1)) ||
        ((escala == null) != (ordem == null))) {
      throw const FormatException('Escala e ordem de atendimento inválidas.');
    }
    final days = _lerDias(map['diasSemana']);
    final uid = map['motoristaUid'];
    if (map['horarioVariavel'] != null && map['horarioVariavel'] is! bool) {
      throw const FormatException('Horário variável inválido.');
    }
    if (uid != null && (uid is! String || uid.trim().isEmpty)) {
      throw const FormatException('Identificador do motorista inválido.');
    }
    if (days.isNotEmpty && map['dataColeta'] != null) {
      throw const FormatException(
        'Use uma data ou dias recorrentes, não ambos.',
      );
    }
    if (days.isNotEmpty &&
        !['Manhã', 'Tarde', 'Noite'].contains(map['turno'])) {
      throw const FormatException('Turno da escala inválido.');
    }
    return CollectionRouteModel(
      escalaId: escala as String?,
      ordemEtapa: ordem as int?,
      motoristaUid: uid as String?,
      horarioVariavel: map['horarioVariavel'] == true,
      diasSemana: days,
      id: map['id'] ?? '',
      dia: map['dia'] ?? '',
      bairro: map['bairro'] ?? '',
      tempoEstimado: map['tempoEstimado'] ?? '',
      motorista: map['motorista'] ?? '',
      emailMotorista: map['emailMotorista'] ?? '',
      veiculo: map['veiculo'] ?? '',
      turno: map['turno'] ?? '',
      status: map['status'] ?? 'Pendente',
      dataColeta: _lerData(map['dataColeta']),
      pontos: map['pontos'] == null
          ? []
          : List<RoutePointModel>.from(
              (map['pontos'] as List).map(
                (ponto) =>
                    RoutePointModel.fromMap(Map<String, dynamic>.from(ponto)),
              ),
            ),
    );
  }
}
