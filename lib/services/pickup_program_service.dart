import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Apenas o vínculo próprio e resumos identificados, sem consultas à frota.
class PickupProgramService {
  Stream<List<Map<String, dynamic>>> watch() {
    final db = FirebaseFirestore.instance;
    final subscriptions =
        <String, StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>>{};
    final values = <String, Map<String, dynamic>>{};
    final failures = <String, Object>{};
    Object? bindingError;
    StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? binding;
    StreamSubscription<User?>? auth;
    Timer? timer;
    late StreamController<List<Map<String, dynamic>>> controller;
    int generation = 0, bindingRevision = 0;
    void emit() {
      if (controller.isClosed) return;
      if (bindingError != null || failures.isNotEmpty) {
        controller.addError(bindingError ?? failures.values.first);
        return;
      }
      final now = DateTime.now();
      controller.add(
        values.values
            .where(
              (v) =>
                  v['validoAte'] is Timestamp &&
                  (v['validoAte'] as Timestamp).toDate().isAfter(now),
            )
            .toList(),
      );
    }

    Future<void> clear() async {
      generation++;
      await binding?.cancel();
      binding = null;
      for (final s in subscriptions.values) {
        await s.cancel();
      }
      subscriptions.clear();
      values.clear();
      failures.clear();
      bindingError = null;
    }

    controller = StreamController(
      onListen: () {
        timer = Timer.periodic(const Duration(seconds: 30), (_) => emit());
        auth = FirebaseAuth.instance.authStateChanges().listen((user) async {
          await clear();
          emit();
          if (user == null ||
              controller.isClosed ||
              FirebaseAuth.instance.currentUser?.uid != user.uid) {
            return;
          }
          final g = generation;
          binding = db
              .collection('vinculos_moradores')
              .doc(user.uid)
              .snapshots(includeMetadataChanges: true)
              .listen(
                (s) async {
                  if (g != generation || controller.isClosed) return;
                  bindingError = null;
                  final revision = ++bindingRevision;
                  final d = s.data();
                  final entries = d?['atendimentos'];
                  final ids = <String>{};
                  if (d?['aprovado'] == true &&
                      !s.metadata.isFromCache &&
                      !s.metadata.hasPendingWrites) {
                    if (entries is Map) {
                      ids.addAll(entries.keys.whereType<String>());
                    } else if (d?['configuracao'] is Map &&
                        d?['configuracao']['rotaId'] is String) {
                      ids.add(d!['configuracao']['rotaId']);
                    }
                  }
                  for (final sub in subscriptions.values.toList()) {
                    await sub.cancel();
                  }
                  if (g != generation ||
                      revision != bindingRevision ||
                      controller.isClosed) {
                    return;
                  }
                  subscriptions.clear();
                  values.clear();
                  failures.clear();
                  for (final id in ids) {
                    if (subscriptions.containsKey(id)) continue;
                    subscriptions[id] = db
                        .collection('programacao_pontos')
                        .doc(id)
                        .snapshots(includeMetadataChanges: true)
                        .listen(
                          (doc) {
                            if (g != generation ||
                                revision != bindingRevision ||
                                controller.isClosed) {
                              return;
                            }
                            failures.remove(id);
                            values.remove(id);
                            if (doc.exists &&
                                !doc.metadata.isFromCache &&
                                !doc.metadata.hasPendingWrites) {
                              values[id] = {'id': id, ...doc.data()!};
                            }
                            emit();
                          },
                          onError: (Object error, StackTrace stack) {
                            if (g == generation &&
                                revision == bindingRevision) {
                              values.remove(id);
                              failures[id] = error;
                              if (!controller.isClosed) {
                                controller.addError(error, stack);
                              }
                            }
                          },
                        );
                  }
                  emit();
                },
                onError: (Object e) {
                  if (g != generation || controller.isClosed) return;
                  values.clear();
                  bindingError = e;
                  controller.addError(e);
                },
              );
        });
      },
      onCancel: () async {
        timer?.cancel();
        await auth?.cancel();
        await clear();
      },
    );
    return controller.stream;
  }
}
