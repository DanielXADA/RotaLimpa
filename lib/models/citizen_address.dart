String neighborhoodKey(String value) {
  var result = value.trim().toLowerCase();
  const groups = {
    'a': 'áàâãä',
    'e': 'éèêë',
    'i': 'íìîï',
    'o': 'óòôõö',
    'u': 'úùûü',
    'c': 'ç',
  };
  groups.forEach((letter, accents) {
    for (final accent in accents.split('')) {
      result = result.replaceAll(accent, letter);
    }
  });
  return result.replaceAll(RegExp(r'\s+'), ' ');
}

String? registeredNeighborhood(Map<String, dynamic>? profile) {
  final address = profile?['endereco'];
  if (address is! Map) return null;
  if (address['cidade'] is! String ||
      address['uf'] is! String ||
      address['bairro'] is! String) {
    return null;
  }
  if (neighborhoodKey(address['cidade']) != 'belem' ||
      address['uf'].toString().trim().toUpperCase() != 'PA') {
    return null;
  }
  final bairro = address['bairro'].toString().trim();
  return bairro.isEmpty ? null : bairro;
}
