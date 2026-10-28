import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/driver_credentials.dart';
import '../models/saved_driver_access.dart';

/// Resolve somente um identificador público conhecido. Nunca consulta o cofre.
class DriverLoginResolver {
  DriverLoginResolver({FirebaseFirestore? firestore}) : _db = firestore;
  final FirebaseFirestore? _db;
  Future<String> resolve(String id) async {
    final normalized = id.trim().toUpperCase();
    if (!DriverCredentials.validId(normalized)) {
      throw const FormatException('ID de motorista inválido.');
    }
    final snapshot = await (_db ?? FirebaseFirestore.instance)
        .collection('acessos_motoristas')
        .doc(normalized)
        .get(const GetOptions(source: Source.server));
    return resolveData(normalized, snapshot.data());
  }

  static String resolveData(String id, Map<String, dynamic>? data) {
    if (!DriverCredentials.validId(id)) {
      throw const FormatException('ID de motorista inválido.');
    }
    if (data == null) return DriverCredentials.authEmail(id);
    if (data['ativo'] != true ||
        data['emailAuth'] is! String ||
        !SavedDriverAccess.internalEmail(data['emailAuth'])) {
      throw const FormatException(
        'Este ID foi substituído. Use o crachá atual.',
      );
    }
    return data['emailAuth'];
  }
}
