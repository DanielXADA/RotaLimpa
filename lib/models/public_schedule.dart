class PublicSchedule {
  static const municipalityId = 1501402;
  static const periods = ['Manhã', 'Tarde', 'Noite', 'Horário variável'];
  static const dayNames = [
    'Segunda',
    'Terça',
    'Quarta',
    'Quinta',
    'Sexta',
    'Sábado',
    'Domingo',
  ];
  final String id;
  final String bairro;
  final List<int> diasSemana;
  final String periodo;
  final bool publicado;
  PublicSchedule({
    required this.id,
    required String bairro,
    required List<int> diasSemana,
    required this.periodo,
    required this.publicado,
  }) : bairro = bairro.trim(),
       diasSemana = List.unmodifiable([...diasSemana]..sort()) {
    if (this.bairro.isEmpty ||
        this.bairro.length > 100 ||
        !periods.contains(periodo) ||
        diasSemana.isEmpty ||
        diasSemana.length > 7 ||
        diasSemana.toSet().length != diasSemana.length ||
        diasSemana.any((d) => d < 1 || d > 7)) {
      throw const FormatException(
        'Informe bairro, dias válidos e período de coleta.',
      );
    }
  }
  factory PublicSchedule.fromMap(String id, Map<String, dynamic> data) {
    if (data['municipioId'] != municipalityId ||
        data['bairro'] is! String ||
        data['periodo'] is! String ||
        data['publicado'] is! bool ||
        data['diasSemana'] is! List ||
        (data['diasSemana'] as List).any((d) => d is! int)) {
      throw const FormatException('Cronograma inválido.');
    }
    return PublicSchedule(
      id: id,
      bairro: data['bairro'],
      diasSemana: List<int>.from(data['diasSemana']),
      periodo: data['periodo'],
      publicado: data['publicado'],
    );
  }
  String get diasDescricao =>
      diasSemana.map((d) => dayNames[d - 1]).join(' • ');
  Map<String, dynamic> toMap() => {
    'municipioId': municipalityId,
    'bairro': bairro,
    'diasSemana': diasSemana,
    'periodo': periodo,
    'publicado': publicado,
  };
}
