/// Chaves globais: um recurso não pode ser reservado em outro terminal
/// no mesmo dia/turno. A exclusividade exige transação e regras no servidor.
class WeeklyResourceReservation {
  WeeklyResourceReservation({
    required this.terminalId,
    required this.scheduleId,
    required this.driverId,
    required this.vehicleId,
    required this.lineId,
    required List<int> days,
    required this.shift,
  }) : days = List.unmodifiable(days.toSet().toList()..sort()) {
    if (!RegExp(r'^[A-Z0-9_-]{2,30}$').hasMatch(terminalId) ||
        [scheduleId, driverId, vehicleId, lineId].any(
          (id) =>
              id.trim().isEmpty || id.contains('/') || id == '.' || id == '..',
        ) ||
        !lineId.startsWith('$terminalId:') ||
        !RegExp(r'^[A-Z0-9_-]{2,30}$').hasMatch(
          lineId.substring(terminalId.length + 1),
        ) ||
        days.isEmpty ||
        days.any((day) => day < 1 || day > 7) ||
        days.toSet().length != days.length ||
        !shifts.containsKey(shift)) {
      throw const FormatException('Terminal, linha e calendário inválidos.');
    }
  }

  static const shifts = {'Manhã': 'manha', 'Tarde': 'tarde', 'Noite': 'noite'};
  final String terminalId, scheduleId, driverId, vehicleId, lineId, shift;
  final List<int> days;

  /// Codificação sem colisões, inclusive para IDs com separadores.
  String _key(String kind, String id, int day) =>
      '${kind}_${Uri.encodeComponent(id)}_${day}_${shifts[shift]}';

  Map<String, Map<String, dynamic>> get documents => {
    for (final day in days)
      for (final resource in {
        'motorista': driverId,
        'veiculo': vehicleId,
        'linha': lineId,
      }.entries)
        _key(resource.key, resource.value, day): {
          'terminalId': terminalId,
          'escalaId': scheduleId,
          'tipoRecurso': resource.key,
          'recursoId': resource.value,
          'diaSemana': day,
          'turno': shift,
        },
  };

  bool conflictsWith(WeeklyResourceReservation other) =>
      shift == other.shift &&
      days.any(other.days.contains) &&
      (driverId == other.driverId ||
          vehicleId == other.vehicleId ||
          lineId == other.lineId);
}
