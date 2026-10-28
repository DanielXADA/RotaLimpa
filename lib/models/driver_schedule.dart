import 'collection_route_model.dart';

/// Uma ocorrência de trabalho. Bairros são etapas, não identidades.
class DriverSchedule {
  final String id;
  final DateTime data;
  final List<CollectionRouteModel> etapas;
  DriverSchedule._(this.id, this.data, List<CollectionRouteModel> etapas)
    : etapas = List.unmodifiable(etapas);
  String get veiculo => etapas.first.veiculo;
  String get motorista => etapas.first.motorista;
  String get turno => etapas.first.turno;
  bool get ordemConfirmada => etapas.every((r) => r.ordemEtapa != null);

  static List<DriverSchedule> paraDia(
    Iterable<CollectionRouteModel> rotas,
    String email,
    DateTime dia, {
    String? uid,
  }) {
    final grupos = <String, List<CollectionRouteModel>>{};
    final ids = <String>{};
    for (final rota in rotas) {
      if (!rota.pertenceAoMotorista(email, uid: uid)) {
        continue;
      }
      if (!ids.add(rota.id)) {
        throw const FormatException('Etapa duplicada na escala.');
      }
      final chave = rota.escalaId == null
          ? 'legado:${rota.id}'
          : 'escala:${rota.escalaId}';
      grupos.putIfAbsent(chave, () => []).add(rota);
    }
    final escalas = <DriverSchedule>[];
    for (final grupo in grupos.entries) {
      final etapas = grupo.value;
      final primeira = etapas.first;
      if (!etapas.any((r) => r.disponivelEm(dia))) continue;
      if (etapas.any((r) => !r.disponivelEm(dia))) {
        throw const FormatException(
          'A escala tem etapas com calendário incompatível.',
        );
      }
      if (primeira.escalaId != null) {
        if (etapas.any(
          (r) =>
              r.veiculo != primeira.veiculo ||
              r.turno != primeira.turno ||
              r.motoristaUid != primeira.motoristaUid ||
              r.emailMotorista.trim().toLowerCase() !=
                  primeira.emailMotorista.trim().toLowerCase() ||
              r.ordemEtapa == null,
        )) {
          throw const FormatException(
            'A escala tem atribuições incompatíveis.',
          );
        }
        etapas.sort((a, b) => a.ordemEtapa!.compareTo(b.ordemEtapa!));
        for (var i = 0; i < etapas.length; i++) {
          if (etapas[i].ordemEtapa != i + 1) {
            throw const FormatException(
              'A sequência da escala está incompleta.',
            );
          }
        }
      }
      escalas.add(
        DriverSchedule._(
          grupo.key,
          DateTime(dia.year, dia.month, dia.day),
          etapas,
        ),
      );
    }
    escalas.sort((a, b) {
      final turno = a.etapas.first.ordemTurno.compareTo(
        b.etapas.first.ordemTurno,
      );
      return turno != 0 ? turno : a.id.compareTo(b.id);
    });
    return escalas;
  }
}
