import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'admin_vehicle_service.dart';

class TruckBinding {
  const TruckBinding(this.deviceId, this.truckId, this.name, this.terminalId);
  final String deviceId, truckId, name, terminalId;
  Map<String, dynamic> get executionFields => {
    'aparelhoId': deviceId,
    'caminhaoId': truckId,
    'caminhaoNome': name,
  };
}

/// O identificador é da instalação, não do motorista. Não é IMEI nem prova de hardware.
class TruckDeviceService {
  TruckDeviceService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    Future<String> Function()? installationId,
  }) : db = firestore ?? FirebaseFirestore.instance,
       auth = auth ?? FirebaseAuth.instance,
       _installationId = installationId ?? localInstallationId;
  final FirebaseFirestore db;
  final FirebaseAuth auth;
  final Future<String> Function() _installationId;
  static Future<String>? _localId;
  static Future<String> localInstallationId() => _localId ??= _loadId();
  static Future<String> _loadId() async {
    final prefs = await SharedPreferences.getInstance();
    const key = 'truck_installation_v1';
    final saved = prefs.getString(key);
    if (saved != null && validCode(saved)) return saved;
    final random = Random.secure();
    final id = List.generate(
      24,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join().toUpperCase();
    if (!await prefs.setString(key, id)) {
      throw StateError('Não foi possível identificar este aparelho.');
    }
    return id;
  }

  static String normalizeCode(String code) =>
      code.replaceAll(RegExp(r'\s|-'), '').toUpperCase();
  static bool validCode(String code) =>
      RegExp(r'^[A-F0-9]{48}$').hasMatch(code);

  Future<TruckBinding?> current() async {
    final owner = auth.currentUser?.uid;
    if (owner == null) throw StateError('Entre como motorista.');
    final id = await _installationId();
    final doc = await db
        .doc('aparelhos_caminhoes/$id')
        .get(const GetOptions(source: Source.server));
    if (!doc.exists || doc.data()?['ativo'] != true) return null;
    final data = doc.data()!;
    final profile = await db
        .doc('usuarios/$owner')
        .get(const GetOptions(source: Source.server));
    if (auth.currentUser?.uid != owner ||
        profile.data()?['terminalId'] != data['terminalId']) {
      throw StateError(
        'Este caminhão pertence a outro terminal. Procure a central.',
      );
    }
    return TruckBinding(
      id,
      data['caminhaoId'] as String,
      data['nome'] as String,
      data['terminalId'] as String,
    );
  }

  Future<String> requestPairing() async {
    final owner = auth.currentUser?.uid;
    if (owner == null) throw StateError('Entre como motorista.');
    final id = await _installationId();
    final profile = await db
        .doc('usuarios/$owner')
        .get(const GetOptions(source: Source.server));
    final terminal = profile.data()?['terminalId']?.toString() ?? '';
    if (terminal.isEmpty) {
      throw StateError('O motorista precisa estar vinculado a um terminal.');
    }
    await db.doc('solicitacoes_aparelhos/$id').set({
      'motoristaUid': owner,
      'terminalId': terminal,
      'solicitadoEm': FieldValue.serverTimestamp(),
      'expiraEm': Timestamp.fromDate(
        DateTime.now().add(const Duration(minutes: 15)),
      ),
    });
    return id;
  }

  /// Só a administração recente pode aprovar; o código precisa ter sido gerado no aparelho.
  Future<void> approve({
    required String code,
    required String name,
    String? existingTruckId,
  }) async {
    final id = normalizeCode(code), label = name.trim();
    if (!validCode(id) || label.isEmpty || label.length > 100) {
      throw const FormatException(
        'Confira o código do aparelho e a identificação do caminhão.',
      );
    }
    final truckId =
        existingTruckId ??
        AdminVehicleDetails(name: label, plate: '', model: '').newId;
    await db.runTransaction((tx) async {
      final request = await tx.get(db.doc('solicitacoes_aparelhos/$id'));
      final device = await tx.get(db.doc('aparelhos_caminhoes/$id'));
      final truck = await tx.get(db.doc('veiculos/$truckId'));
      final lock = await tx.get(db.doc('caminhoes_operacao/$truckId'));
      final legacyVehicle = truck.data()?['nome']?.toString();
      final legacyActive = legacyVehicle == null
          ? null
          : await tx.get(db.collection('veiculos_ativos').doc(legacyVehicle));
      final legacyScale = truck.data()?['escalaAtualId']?.toString() ?? '';
      final legacyLock = legacyScale.isEmpty
          ? null
          : await tx.get(db.doc('escalas/$legacyScale/controle/execucao'));
      if ((legacyActive?.exists == true &&
              legacyActive!.data()?['status'] != 'concluido') ||
          (legacyLock?.exists == true &&
              legacyLock!.data()?['status'] != 'concluido')) {
        throw StateError(
          'Encerre a coleta anterior deste caminhão antes de vincular o aparelho.',
        );
      }
      final data = request.data();
      if (existingTruckId == null && truck.exists) {
        throw StateError(
          'Já existe um caminhão com essa identificação. Selecione o cadastro existente.',
        );
      }
      if (data == null ||
          data['expiraEm'] is! Timestamp ||
          !(data['expiraEm'] as Timestamp).toDate().isAfter(DateTime.now())) {
        throw StateError(
          'Código vencido ou inexistente. Gere outro pedido no GPSColetaRT.',
        );
      }
      if (device.data()?['ativo'] == true) {
        throw StateError(
          'Este aparelho já foi identificado. Revogue o vínculo antes de reutilizá-lo.',
        );
      }
      if (lock.exists && lock.data()?['status'] != 'concluido') {
        throw StateError(
          'Encerre a coleta do caminhão antes de trocar o aparelho.',
        );
      }
      if (existingTruckId != null &&
          (!truck.exists ||
              truck.data()?['ativo'] != true ||
              truck.data()?['terminalId'] != data['terminalId'])) {
        throw StateError('O caminhão precisa estar ativo no mesmo terminal.');
      }
      if ((truck.data()?['aparelhoId'] ?? '').toString().isNotEmpty) {
        throw StateError(
          'Este caminhão já tem um aparelho. Revogue o vínculo anterior primeiro.',
        );
      }
      if (existingTruckId == null) {
        tx.set(db.doc('veiculos/$truckId'), {
          'nome': label,
          'ativo': true,
          'terminalId': data['terminalId'],
          'aparelhoId': id,
          'criadoEm': FieldValue.serverTimestamp(),
        });
      } else {
        tx.update(db.doc('veiculos/$truckId'), {
          'aparelhoId': id,
          'atualizadoEm': FieldValue.serverTimestamp(),
        });
      }
      tx.set(db.doc('aparelhos_caminhoes/$id'), {
        'caminhaoId': truckId,
        'nome': truck.data()?['nome'] ?? label,
        'terminalId': data['terminalId'],
        'ativo': true,
        'vinculadoEm': FieldValue.serverTimestamp(),
        'autorUid': auth.currentUser!.uid,
      });
      tx.delete(db.doc('solicitacoes_aparelhos/$id'));
    });
  }

  Future<void> revoke(String deviceId) async {
    await db.runTransaction((tx) async {
      final ref = db.doc('aparelhos_caminhoes/$deviceId');
      final device = await tx.get(ref);
      if (!device.exists || device.data()?['ativo'] != true) {
        throw StateError('Vínculo já indisponível.');
      }
      final truckId = device.data()!['caminhaoId'] as String;
      final lock = await tx.get(db.doc('caminhoes_operacao/$truckId'));
      if (lock.exists && lock.data()?['status'] != 'concluido') {
        throw StateError(
          'Encerre a coleta, inclusive se pausada, antes de revogar.',
        );
      }
      tx.update(ref, {
        'ativo': false,
        'revogadoEm': FieldValue.serverTimestamp(),
      });
      tx.update(db.doc('veiculos/$truckId'), {
        'aparelhoId': '',
        'atualizadoEm': FieldValue.serverTimestamp(),
      });
    });
  }
}
