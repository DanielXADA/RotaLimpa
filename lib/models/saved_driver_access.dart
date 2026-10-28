import 'package:cloud_firestore/cloud_firestore.dart';
import 'driver_credentials.dart';

class SavedDriverAccess {
  const SavedDriverAccess({
    required this.uid,
    required this.id,
    required this.password,
    required this.email,
    required this.version,
    this.pending,
  });
  final String uid, id, password, email;
  final int version;
  final PendingDriverAccess? pending;
  static bool internalEmail(String value) => RegExp(
    r'^rl-[a-f0-9]{12}@motoristas\.rotalimpa\.internal$',
  ).hasMatch(value);
  factory SavedDriverAccess.fromMap(String uid, Map<String, dynamic> map) {
    final id = map['loginId'],
        password = map['senha'],
        email = map['emailAuth'],
        version = map['versao'];
    if (map['motoristaUid'] != uid ||
        id is! String ||
        !DriverCredentials.validId(id) ||
        password is! String ||
        !DriverCredentials.validPin(password) ||
        email is! String ||
        !internalEmail(email) ||
        version is! int ||
        version < 1) {
      throw const FormatException(
        'Credencial salva inválida. Solicite recuperação assistida.',
      );
    }
    return SavedDriverAccess(
      uid: uid,
      id: id,
      password: password,
      email: email,
      version: version,
      pending: map['pendente'] == null
          ? null
          : PendingDriverAccess.fromMap(
              Map<String, dynamic>.from(map['pendente'] as Map),
            ),
    );
  }
  Map<String, dynamic> fields(String actor) => {
    'motoristaUid': uid,
    'loginId': id,
    'senha': password,
    'emailAuth': email,
    'versao': version,
    'atualizadoPor': actor,
    'atualizadoEm': FieldValue.serverTimestamp(),
  };
}

class PendingDriverAccess {
  const PendingDriverAccess({
    required this.operation,
    required this.id,
    required this.password,
  });
  final String operation, id, password;
  factory PendingDriverAccess.fromMap(Map<String, dynamic> map) {
    if (map['operacaoId'] is! String ||
        (map['operacaoId'] as String).isEmpty ||
        map['loginId'] is! String ||
        !DriverCredentials.validId(map['loginId']) ||
        map['senha'] is! String ||
        !DriverCredentials.validPin(map['senha'])) {
      throw const FormatException(
        'Renovação pendente inválida. Solicite recuperação assistida.',
      );
    }
    return PendingDriverAccess(
      operation: map['operacaoId'],
      id: map['loginId'],
      password: map['senha'],
    );
  }
  Map<String, dynamic> toMap() => {
    'operacaoId': operation,
    'loginId': id,
    'senha': password,
  };
}
