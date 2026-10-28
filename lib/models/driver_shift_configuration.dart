class DriverShiftWindow {
  const DriverShiftWindow({
    required this.name,
    required this.startMinutes,
    required this.endMinutes,
    required this.claimLeadMinutes,
  });

  final String name;
  final int startMinutes, endMinutes, claimLeadMinutes;

  String get start => _clock(startMinutes);
  String get end => _clock(endMinutes);
  String get claimStart => _clock(startMinutes - claimLeadMinutes);

  DriverShiftWindow copyWith({
    int? startMinutes,
    int? endMinutes,
    int? claimLeadMinutes,
  }) => DriverShiftWindow(
    name: name,
    startMinutes: startMinutes ?? this.startMinutes,
    endMinutes: endMinutes ?? this.endMinutes,
    claimLeadMinutes: claimLeadMinutes ?? this.claimLeadMinutes,
  );

  Map<String, dynamic> toMap() => {
    'inicio': start,
    'fim': end,
    'inicioMinutos': startMinutes,
    'fimMinutos': endMinutes,
    'antecedenciaMinutos': claimLeadMinutes,
  };

  static DriverShiftWindow fromMap(String name, Map<String, dynamic> map) {
    final start = _minutes(map['inicio']);
    final end = _minutes(map['fim']);
    final lead = map['antecedenciaMinutos'];
    if (start == null ||
        end == null ||
        end <= start ||
        lead is! int ||
        lead < 0 ||
        lead > 180 ||
        lead > start) {
      throw const FormatException('Horário de turno inválido.');
    }
    return DriverShiftWindow(
      name: name,
      startMinutes: start,
      endMinutes: end,
      claimLeadMinutes: lead,
    );
  }

  static int? _minutes(dynamic value) {
    final match = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$').firstMatch('$value');
    return match == null
        ? null
        : int.parse(match.group(1)!) * 60 + int.parse(match.group(2)!);
  }

  static String _clock(int minutes) =>
      '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';
}

class DriverShiftConfiguration {
  const DriverShiftConfiguration(this.windows);
  final List<DriverShiftWindow> windows;

  static const defaults = DriverShiftConfiguration([
    DriverShiftWindow(
      name: 'Manhã',
      startMinutes: 7 * 60,
      endMinutes: 12 * 60,
      claimLeadMinutes: 60,
    ),
    DriverShiftWindow(
      name: 'Tarde',
      startMinutes: 12 * 60,
      endMinutes: 17 * 60,
      claimLeadMinutes: 60,
    ),
    DriverShiftWindow(
      name: 'Noite',
      startMinutes: 17 * 60,
      endMinutes: 22 * 60,
      claimLeadMinutes: 60,
    ),
  ]);

  factory DriverShiftConfiguration.fromMap(Map<String, dynamic> map) {
    final shifts = map['turnos'];
    if (shifts is! Map) return defaults;
    return DriverShiftConfiguration([
      for (final name in const ['Manhã', 'Tarde', 'Noite'])
        DriverShiftWindow.fromMap(
          name,
          Map<String, dynamic>.from(shifts[name] as Map),
        ),
    ]);
  }

  Map<String, dynamic> toMap() => {
    for (final window in windows) window.name: window.toMap(),
  };

  DriverShiftWindow? byName(String name) {
    for (final window in windows) {
      if (window.name == name) return window;
    }
    return null;
  }
}
