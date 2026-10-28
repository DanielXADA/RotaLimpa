import 'schedule_definition.dart';
import 'weekly_resource_reservation.dart';

class OperationOption {
  const OperationOption(
    this.id,
    this.name, {
    this.email = '',
    this.operational = false,
    this.terminalId,
    this.courseIds = const [],
  });
  final String id, name, email;
  final bool operational;
  final String? terminalId;
  final List<String> courseIds;
}

class OperationCatalog {
  const OperationCatalog({
    required this.drivers,
    required this.vehicles,
    required this.courses,
    this.terminals = const [],
    this.lines = const [],
  });
  final List<OperationOption> drivers, vehicles, courses, terminals, lines;
}

class OperationDraft {
  OperationDraft({
    this.driver,
    this.vehicle,
    required List<OperationOption> courses,
    required List<int> days,
    required this.shift,
    this.terminalId,
    this.lineId,
    this.selfService = false,
  }) : courses = List.unmodifiable(courses),
       days = List.unmodifiable(days),
       _courseSnapshot = List.unmodifiable(courses) {
    if (terminalId != null || lineId != null) {
      if (!selfService) {
        WeeklyResourceReservation(
          terminalId: terminalId ?? '',
          scheduleId: 'draft',
          driverId: driver!.id,
          vehicleId: vehicle!.id,
          lineId: lineId ?? '',
          days: days,
          shift: shift,
        );
      }
    }
    if ((!selfService &&
            (driver == null ||
                driver!.id.isEmpty ||
                driver!.name.trim().isEmpty ||
                driver!.email.trim().isEmpty ||
                vehicle == null ||
                vehicle!.id.isEmpty ||
                vehicle!.name.trim().isEmpty)) ||
        (selfService && (terminalId == null || lineId == null)) ||
        courses.isEmpty ||
        courses.length > 40 ||
        courses.map((c) => c.id).toSet().length != courses.length ||
        courses.any((c) => c.id.isEmpty) ||
        days.isEmpty ||
        days.any((d) => d < 1 || d > 7) ||
        days.toSet().length != days.length ||
        !['Manhã', 'Tarde', 'Noite'].contains(shift)) {
      throw const FormatException(
        'Confira terminal, linha, dias, turno, percursos e atribuição.',
      );
    }
  }
  final OperationOption? driver, vehicle;
  final List<OperationOption> courses;
  final List<OperationOption> _courseSnapshot;
  final List<int> days;
  final String shift;
  final String? terminalId, lineId;
  final bool selfService;
  Map<String, dynamic> toMap(String id) {
    final stages = [
      for (var i = 0; i < _courseSnapshot.length; i++)
        {
          'rotaId': '${id}_etapa_${i + 1}',
          'percursoId': _courseSnapshot[i].id,
          'ordem': i + 1,
        },
    ];
    final map = <String, dynamic>{
      if (terminalId != null) 'terminalId': terminalId,
      if (lineId != null) 'linhaId': lineId,
      if (!selfService) 'motoristaUid': driver!.id,
      if (!selfService) 'motorista': driver!.name,
      if (!selfService) 'emailRegistro': driver!.email.trim().toLowerCase(),
      if (!selfService) 'veiculoId': vehicle!.id,
      'modoAtribuicao': selfService ? 'reivindicacao' : 'administrativa',
      'turno': shift,
      'status': 'Rascunho',
      'diasSemana': [...days]..sort(),
      'horarioVariavel': true,
      'etapas': stages,
      'rotasIds': stages.map((s) => s['rotaId']).toList(),
      'percursosIds': _courseSnapshot.map((c) => c.id).toList(),
    };
    if (!selfService) ScheduleDefinition.fromMap(id, map);
    return map;
  }
}
