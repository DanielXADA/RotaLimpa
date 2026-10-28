class DriverOffer {
  const DriverOffer({
    required this.id,
    required this.lineName,
    required this.shift,
    required this.start,
    required this.end,
    required this.neighborhoods,
    required this.stages,
  });

  final String id, lineName, shift, start, end;
  final List<String> neighborhoods;
  final int stages;

  factory DriverOffer.fromMap(Map<String, dynamic> map) {
    String text(String key) {
      final value = map[key];
      if (value is! String || value.trim().isEmpty) {
        throw FormatException('Oferta sem $key.');
      }
      return value;
    }

    final stages = map['etapas'];
    final neighborhoods = map['bairros'];
    if (stages is! int || stages < 1 || neighborhoods is! List) {
      throw const FormatException('Oferta de escala inválida.');
    }
    return DriverOffer(
      id: text('id'),
      lineName: text('linhaNome'),
      shift: text('turno'),
      start: text('inicio'),
      end: text('fim'),
      neighborhoods: List.unmodifiable(neighborhoods.whereType<String>()),
      stages: stages,
    );
  }
}
