import 'admin_insights.dart';
import 'collection_route_model.dart';
import 'admin_operational_report.dart';

DateTime operationalToday([DateTime? now]) {
  final local = belemTime(now ?? DateTime.now());
  return DateTime.utc(local.year, local.month, local.day);
}

DateTime weekMonday(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day - date.weekday + 1);

/// Calendar projection only: never activates, claims or reserves an assignment.
/// Null means missing/invalid calendar and must not become daily service.
bool? scaleOccursOn(AdminRecord scale, DateTime day) {
  if (scale.data['arquivado'] == true) return false;
  try {
    final model = CollectionRouteModel.fromMap({
      'diasSemana': scale.data['diasSemana'],
      'dataColeta': scale.data['dataColeta'],
      'turno': scale.data['turno'],
    });
    if (!model.recorrente && model.dataColeta == null) return null;
    return model.disponivelEm(day);
  } on FormatException {
    return null;
  } on TypeError {
    return null;
  }
}

String calendarDayLabel(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}';
