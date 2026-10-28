import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/driver_shift_configuration.dart';

class DriverShiftConfigurationService {
  DriverShiftConfigurationService({FirebaseFirestore? firestore})
    : _customFirestore = firestore;

  final FirebaseFirestore? _customFirestore;
  FirebaseFirestore get db => _customFirestore ?? FirebaseFirestore.instance;
  DocumentReference<Map<String, dynamic>> get ref =>
      db.collection('configuracao_administrativa').doc('turnos_motoristas');

  Future<DriverShiftConfiguration> load() async =>
      DriverShiftConfiguration.fromMap((await ref.get()).data() ?? const {});

  Future<void> save(DriverShiftConfiguration configuration) async {
    await ref.set({
      'versao': 1,
      'turnos': configuration.toMap(),
      'atualizadoEm': FieldValue.serverTimestamp(),
    });
  }
}
