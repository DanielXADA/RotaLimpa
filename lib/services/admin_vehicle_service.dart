import 'package:cloud_firestore/cloud_firestore.dart';

class AdminVehicleDetails {
  AdminVehicleDetails({
    required String name,
    required String plate,
    required String model,
    String capacity = '',
  }) : name = name.trim(),
       plate = plate.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), ''),
       model = model.trim(),
       capacity = capacity.trim().isEmpty
           ? null
           : double.tryParse(capacity.replaceAll(',', '.')) {
    if (this.name.isEmpty || this.name.length > 100 || this.model.length > 100) {
      throw const FormatException('Informe um nome com até 100 caracteres.');
    }
    if (this.plate.isNotEmpty &&
        !RegExp(r'^[A-Z]{3}[0-9][A-Z0-9][0-9]{2}$').hasMatch(this.plate)) {
      throw const FormatException(
        'Confira a placa: use o formato ABC1234 ou ABC1D23.',
      );
    }
    if (capacity.trim().isNotEmpty &&
        (this.capacity == null ||
            !this.capacity!.isFinite ||
            this.capacity! <= 0)) {
      throw const FormatException(
        'Informe uma capacidade maior que zero ou deixe o campo vazio.',
      );
    }
  }
  final String name, plate, model;
  final double? capacity;
  Map<String, dynamic> get metadata => {
    'placa': plate,
    'modelo': model,
    'capacidade': capacity,
  };
  Map<String, dynamic> get newRecord => {
    'nome': name,
    'ativo': true,
    ...metadata,
  };
  String get newId =>
      'veiculo_${name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_')}';
}

class AdminVehicleService {
  Future<void> save(AdminVehicleDetails details, {String? id}) async {
    final db = FirebaseFirestore.instance;
    final ref = db.collection('veiculos').doc(id ?? details.newId);
    if (id == null) {
      final existing = await db.collection('veiculos').get();
      if (existing.docs.any(
        (d) =>
            (d.data()['nome'] ?? '').toString().trim().toLowerCase() ==
            details.name.toLowerCase(),
      )) {
        throw StateError('Já existe um veículo com esse nome.');
      }
    }
    await db.runTransaction((transaction) async {
      final current = await transaction.get(ref);
      if (id == null) {
        if (current.exists) {
          throw StateError('Já existe um veículo com esse nome.');
        }
        transaction.set(ref, {
          ...details.newRecord,
          'criadoEm': FieldValue.serverTimestamp(),
        });
      } else {
        if (!current.exists) {
          throw StateError(
            'O veículo não foi encontrado. Atualize o cadastro.',
          );
        }
        if (current.data()?['nome'] != details.name) {
          throw StateError('O nome do veículo mudou. Reabra os detalhes.');
        }
        // Preserve the name used by tracking, activity and current assignment.
        transaction.update(ref, {
          ...details.metadata,
          'atualizadoEm': FieldValue.serverTimestamp(),
        });
      }
    });
  }
}
