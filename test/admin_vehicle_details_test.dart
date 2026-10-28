import 'package:coleta_gps/services/admin_vehicle_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('cadastro normaliza placa e capacidade sem atribuir escala', () {
    final vehicle = AdminVehicleDetails(
      name: ' Caminhão 06 ',
      plate: 'abc-1d23',
      model: ' Modelo ',
      capacity: '14,5',
    );
    expect(vehicle.name, 'Caminhão 06');
    expect(vehicle.plate, 'ABC1D23');
    expect(vehicle.capacity, 14.5);
    expect(vehicle.newRecord['ativo'], true);
    expect(vehicle.newRecord.containsKey('escalaAtualId'), false);
    expect(
      vehicle.metadata.keys,
      unorderedEquals(['placa', 'modelo', 'capacidade']),
    );
    expect(vehicle.metadata.containsKey('nome'), false);
    expect(vehicle.metadata.containsKey('ativo'), false);
  });
  test('cadastro aceita dados desconhecidos e rejeita valores inválidos', () {
    final empty = AdminVehicleDetails(
      name: 'Caminhão 06',
      plate: '',
      model: '',
    );
    expect(empty.capacity, isNull);
    for (final plate in ['123', 'ABC12345', 'AAA000X']) {
      expect(
        () => AdminVehicleDetails(name: 'Caminhão', plate: plate, model: ''),
        throwsFormatException,
      );
    }
    for (final capacity in ['0', '-2', 'NaN', 'Infinity', 'abc']) {
      expect(
        () => AdminVehicleDetails(
          name: 'Caminhão',
          plate: '',
          model: '',
          capacity: capacity,
        ),
        throwsFormatException,
      );
    }
    expect(
      () => AdminVehicleDetails(name: '', plate: '', model: ''),
      throwsFormatException,
    );
  });
}
