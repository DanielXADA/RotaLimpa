import 'package:flutter_test/flutter_test.dart';
import 'package:coleta_gps/models/weekly_resource_reservation.dart';

void main() {
  WeeklyResourceReservation reservation({
    String terminal = 'TERMINAL-01',
    String driver = 'driver',
    String vehicle = 'truck',
    List<int> days = const [2, 4, 6],
    String shift = 'Manhã',
  }) => WeeklyResourceReservation(
    terminalId: terminal,
    scheduleId: 'scale',
    driverId: driver,
    vehicleId: vehicle,
    lineId: '$terminal:L1',
    days: days,
    shift: shift,
  );

  test('três recursos reservados em cada dia, calendário imutável', () {
    final days = [6, 2, 4];
    final value = reservation(days: days);
    days.clear();
    expect(value.days, [2, 4, 6]);
    expect(value.documents.length, 9);
    expect(() => value.days.add(1), throwsUnsupportedError);
  });
  test('motorista compartilhado conflita mesmo entre terminais', () {
    expect(
      reservation().conflictsWith(
        reservation(terminal: 'TERMINAL-02', vehicle: 'other'),
      ),
      isTrue,
    );
  });
  test('caminhão compartilhado conflita mesmo entre terminais', () {
    expect(
      reservation().conflictsWith(
        reservation(terminal: 'TERMINAL-02', driver: 'other'),
      ),
      isTrue,
    );
  });
  test('linha impede dois conjuntos diferentes no mesmo período', () {
    expect(
      reservation().conflictsWith(
        reservation(driver: 'other', vehicle: 'other'),
      ),
      isTrue,
    );
  });
  test('dias ou turnos diferentes permitem reaproveitamento', () {
    expect(reservation().conflictsWith(reservation(days: [1, 3, 5])), isFalse);
    expect(reservation().conflictsWith(reservation(shift: 'Tarde')), isFalse);
  });
  test('reservas globais não dependem do terminal para motorista', () {
    final first = reservation().documents.keys.where(
      (k) => k.startsWith('motorista'),
    );
    final second = reservation(
      terminal: 'TERMINAL-02',
    ).documents.keys.where((k) => k.startsWith('motorista'));
    expect(first.toList(), second.toList());
  });
  test('dias duplicados, inválidos e turno desconhecido rejeitados', () {
    expect(() => reservation(days: [2, 2]), throwsFormatException);
    expect(() => reservation(days: [0]), throwsFormatException);
    expect(() => reservation(shift: 'Livre'), throwsFormatException);
  });
  test('código da linha com caracteres especiais, tamanho inválido ou letras minúsculas rejeitado', () {
    expect(
      () => WeeklyResourceReservation(
        terminalId: 'TERMINAL-01',
        scheduleId: 'scale',
        driverId: 'driver',
        vehicleId: 'truck',
        lineId: 'TERMINAL-01:L@1*',
        days: const [2, 4, 6],
        shift: 'Manhã',
      ),
      throwsFormatException,
    );
    expect(
      () => WeeklyResourceReservation(
        terminalId: 'TERMINAL-01',
        scheduleId: 'scale',
        driverId: 'driver',
        vehicleId: 'truck',
        lineId: 'TERMINAL-01:A',
        days: const [2, 4, 6],
        shift: 'Manhã',
      ),
      throwsFormatException,
    );
    expect(
      () => WeeklyResourceReservation(
        terminalId: 'TERMINAL-01',
        scheduleId: 'scale',
        driverId: 'driver',
        vehicleId: 'truck',
        lineId: 'TERMINAL-01:linha_01',
        days: const [2, 4, 6],
        shift: 'Manhã',
      ),
      throwsFormatException,
    );
  });
}
