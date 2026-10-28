import 'package:flutter/foundation.dart';
import '../models/collection_route_model.dart';
import '../models/schedule_progress.dart';
import '../features/tracking/data/repositories/sqlite_tracking_session_store.dart';

typedef ProgressSnapshotLoader =
    Future<List<Map<String, dynamic>>> Function(
      String uid,
      Set<String> routes,
      DateTime day,
    );

/// Resumo local, sem transmissão de pontos ou criação de coleta.
class ScheduleProgressService {
  final ProgressSnapshotLoader? loader;
  final Map<String, SqliteTrackingSessionStore> _stores = {};
  ScheduleProgressService({this.loader});
  Future<Map<String, StageProgress>> carregar(
    List<CollectionRouteModel> routes,
    String? uid,
    DateTime day,
  ) async {
    if (routes.isEmpty) return {};
    if (uid == null ||
        uid.isEmpty ||
        (loader == null &&
            (kIsWeb || defaultTargetPlatform != TargetPlatform.android))) {
      return {
        for (final route in routes)
          route.id: const StageProgress(StageProgressStatus.unavailable),
      };
    }
    try {
      final ids = routes.map((r) => r.id).toSet();
      final rows = loader != null
          ? await loader!(uid, ids, day)
          : await _stores
                .putIfAbsent(
                  uid,
                  () => SqliteTrackingSessionStore(ownerUid: uid),
                )
                .readProgressSnapshots(ids, day);
      // Não fecha o handle SQLite: o mapa pode estar usando a mesma conexão.
      return {
        for (final route in routes)
          route.id: StageProgress.paraEtapa(route, day, rows),
      };
    } catch (_) {
      return {
        for (final route in routes)
          route.id: const StageProgress(StageProgressStatus.unavailable),
      };
    }
  }
}
