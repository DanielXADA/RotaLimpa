import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/fleet_plan_draft.dart';

class FleetPlanService {
  final db = FirebaseFirestore.instance;
  Future<void> checkAccess() async {
    await db
        .collection('planos_frota')
        .limit(1)
        .get(const GetOptions(source: Source.server));
  }

  Future<String> save(FleetPlanDraft plan) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw const FormatException('Entre na conta administrativa.');
    }
    final ref = db.collection('planos_frota').doc();
    final batch = db.batch();
    batch.set(ref, {
      ...plan.manifest,
      'autorUid': user.uid,
      'criadoEm': FieldValue.serverTimestamp(),
    });
    for (final entry in plan.stages.entries) {
      batch.set(ref.collection('etapas').doc(entry.key), entry.value);
    }
    await batch.commit();
    return ref.id;
  }
}
