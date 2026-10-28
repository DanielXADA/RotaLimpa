class CollectionTerminal {
  CollectionTerminal({required String name, required String code})
    : name = name.trim(),
      code = code.trim().toUpperCase() {
    if (this.name.isEmpty ||
        this.name.length > 100 ||
        !RegExp(r'^[A-Z0-9_-]{2,30}$').hasMatch(this.code)) {
      throw const FormatException(
        'Informe um nome e um código de 2 a 30 letras, números, traços ou sublinhados.',
      );
    }
  }
  final String name, code;
  String get id => code;
  Map<String, dynamic> toMap() => {
    'nome': name,
    'codigo': code,
    'ativo': true,
    'versao': 1,
  };
}

class CollectionLine {
  CollectionLine({
    required this.terminalId,
    required String name,
    required String code,
    required List<String> courseIds,
  }) : name = name.trim(),
       code = code.trim().toUpperCase(),
       courseIds = List.unmodifiable(courseIds) {
    CollectionTerminal(name: this.name, code: this.code);
    if (!RegExp(r'^[A-Z0-9_-]{2,30}$').hasMatch(terminalId) ||
        courseIds.isEmpty ||
        courseIds.length > 8 ||
        courseIds.toSet().length != courseIds.length ||
        courseIds.any(
          (id) => id.isEmpty || id.contains('/') || id == '.' || id == '..',
        )) {
      throw const FormatException(
        'Escolha o terminal e de 1 a 8 percursos distintos na ordem de atendimento.',
      );
    }
  }
  final String terminalId, name, code;
  final List<String> courseIds;
  String get id => '$terminalId:$code';
  Map<String, dynamic> toMap() => {
    'nome': name,
    'codigo': code,
    'terminalId': terminalId,
    'percursosIds': courseIds,
    'ativo': true,
    'versao': 1,
  };
}
