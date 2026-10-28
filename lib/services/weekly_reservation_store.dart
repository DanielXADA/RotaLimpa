import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/weekly_resource_reservation.dart';

/// Três documentos globais reduzem leituras das regras. Todos os registros
/// são lidos antes de qualquer gravação; o chamador deve usar a MESMA transação
/// para ativar/cancelar a escala. Não publicar sem regras de getAfter.
class WeeklyReservationStore {
  WeeklyReservationStore(this.db);
  final FirebaseFirestore db;

  Future<Map<DocumentReference<Map<String, dynamic>>, Map<String, dynamic>>>
  prepare(
    Transaction tx,
    WeeklyResourceReservation request, {
    bool release = false,
  }) async {
    final result =
        <DocumentReference<Map<String, dynamic>>, Map<String, dynamic>>{};
    for (final resource in {
      'motorista': request.driverId,
      'veiculo': request.vehicleId,
      'linha': request.lineId,
    }.entries) {
      final ref = db
          .collection('reservas_semanais')
          .doc('${resource.key}_${resource.value}');
      final snapshot = await tx.get(ref);
      final data = snapshot.data();
      final raw = data?['ocupacoes'];
      if (data != null &&
          (data['tipoRecurso'] != resource.key ||
              data['recursoId'] != resource.value ||
              raw is! Map)) {
        throw StateError('Reserva inconsistente. Peça revisão à central.');
      }
      final slots = <String, dynamic>{
        if (raw is Map) ...Map<String, dynamic>.from(raw),
      };
      for (final day in request.days) {
        final key = '${day}_${WeeklyResourceReservation.shifts[request.shift]}';
        final owner = slots[key];
        if (release) {
          // Nunca apaga a reserva pertencente a outra escala.
          if (owner == request.scheduleId) slots.remove(key);
        } else {
          if (owner != null && owner != request.scheduleId) {
            throw StateError(
              'Motorista, caminhão ou linha ocupado nesse dia e turno.',
            );
          }
          slots[key] = request.scheduleId;
        }
      }
      result[ref] = {
        'tipoRecurso': resource.key,
        'recursoId': resource.value,
        'ocupacoes': slots,
        'escalaAlteradaId': request.scheduleId,
        'atualizadoEm': FieldValue.serverTimestamp(),
      };
    }
    return result;
  }

  void write(
    Transaction tx,
    Map<DocumentReference<Map<String, dynamic>>, Map<String, dynamic>> prepared,
  ) {
    for (final entry in prepared.entries) {
      tx.set(entry.key, entry.value);
    }
  }
}
