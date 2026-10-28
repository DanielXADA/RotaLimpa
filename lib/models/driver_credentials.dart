import 'dart:math';

class DriverQrCredential {
  const DriverQrCredential(this.id, this.password);
  final String id;
  final String password;
}

/// O ID é público; o PIN é verificado exclusivamente pelo Firebase Auth.
class DriverCredentials {
  static const domain = 'motoristas.rotalimpa.internal';
  static final _pattern = RegExp(r'^RL-[A-F0-9]{12}$');
  static final _passwordPattern = RegExp(r'^[A-HJ-NP-Z2-9]{8}$');
  static const _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static const _qrPrefix = 'rotalimpa-driver:v1:';
  static String generateId() {
    final random = Random.secure();
    return 'RL-${List.generate(6, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join().toUpperCase()}';
  }

  static bool validId(String id) => _pattern.hasMatch(id.trim().toUpperCase());
  static String generatePassword() {
    final random = Random.secure();
    return List.generate(
      8,
      (_) => _alphabet[random.nextInt(_alphabet.length)],
    ).join();
  }

  static bool validPin(String pin) =>
      _passwordPattern.hasMatch(pin.trim().toUpperCase()) ||
      RegExp(r'^[0-9]{8,12}$').hasMatch(pin);

  static String qrPayload(String id, String password) =>
      '$_qrPrefix${id.trim().toUpperCase()}:${password.trim().toUpperCase()}';

  static DriverQrCredential? credentialFromQrPayload(String payload) {
    final value = payload.trim();
    if (!value.startsWith(_qrPrefix)) return null;
    final parts = value.substring(_qrPrefix.length).split(':');
    if (parts.length != 2 || !validId(parts[0]) || !validPin(parts[1])) {
      return null;
    }
    return DriverQrCredential(
      parts[0].trim().toUpperCase(),
      parts[1].trim().toUpperCase(),
    );
  }

  static String authEmail(String id) {
    if (!validId(id)) {
      throw const FormatException(
        'Informe o ID do crachá, no formato RL-XXXXXXXXXXXX.',
      );
    }
    return '${id.trim().toLowerCase()}@$domain';
  }
}
