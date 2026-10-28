import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'public_collection_sample.dart';

/// Somente leitura pontual do ID público aprovado, sem consulta à frota privada.
/// Nunca usa cache local como evidência de acompanhamento em tempo real.
class PublicCollectionFeed {
  PublicCollectionFeed({
    FirebaseFirestore? firestore,
    Stream<DocumentSnapshot<Map<String, dynamic>>> Function(String)? snapshots,
    DateTime Function()? now,
  }) : _firestore = firestore,
       _snapshots = snapshots,
       _now = now ?? DateTime.now;
  final Stream<DocumentSnapshot<Map<String, dynamic>>> Function(String)?
  _snapshots;
  final DateTime Function() _now;
  final FirebaseFirestore? _firestore;

  Stream<PublicCollectionSample?> watch(
    String publicId, {
    bool includeInactiveStatus = false,
  }) {
    if (publicId.isEmpty || publicId.length > 128 || publicId.contains('/')) {
      return Stream.error(
        const FormatException('Identificador público inválido.'),
      );
    }
    StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? subscription;
    Timer? timer;
    Timer? retry;
    var retrySeconds = 1;
    PublicCollectionSample? latest, pendingClock;
    late final StreamController<PublicCollectionSample?> controller;
    void publish() {
      if (!controller.isClosed) {
        final now = _now();
        if (pendingClock?.statusAvailableAt(now) == true) {
          latest = pendingClock;
          pendingClock = null;
        }
        final valid = includeInactiveStatus
            ? latest?.statusAvailableAt(now) == true
            : latest?.availableAt(now) == true;
        controller.add(valid ? latest : null);
      }
    }

    late void Function() listen;
    void fail(Object error, StackTrace stack) {
      latest = null;
      pendingClock = null;
      publish();
      retry?.cancel();
      retry = Timer(Duration(seconds: retrySeconds), listen);
      if (retrySeconds < 30) retrySeconds *= 2;
    }

    listen = () {
      if (controller.isClosed) return;
      unawaited(subscription?.cancel());
      try {
        final snapshots =
            _snapshots?.call(publicId) ??
            (_firestore ?? FirebaseFirestore.instance)
                .collection('acompanhamento_publico')
                .doc(publicId)
                .snapshots(includeMetadataChanges: true);
        subscription = snapshots.listen((snapshot) {
          retrySeconds = 1;
          final previous = latest;
          latest = null;
          pendingClock = null;
          try {
            if (snapshot.exists &&
                !snapshot.metadata.isFromCache &&
                !snapshot.metadata.hasPendingWrites) {
              final candidate = PublicCollectionSample.fromMap(
                snapshot.data()!,
              );
              final now = _now();
              final future =
                  candidate.sample.location.observedAt.isAfter(now) ||
                  candidate.updatedAt.isAfter(now);
              final bounded =
                  candidate.sample.location.observedAt.difference(now) <=
                      PublicCollectionSample.maxClockSkew &&
                  candidate.updatedAt.difference(now) <=
                      PublicCollectionSample.maxClockSkew;
              final sameOccurrence =
                  previous != null &&
                  previous.sample.sessionId == candidate.sample.sessionId &&
                  previous.sample.location.revision ==
                      candidate.sample.location.revision &&
                  previous.sample.location.passId ==
                      candidate.sample.location.passId &&
                  previous.sample.location.streetId ==
                      candidate.sample.location.streetId;
              // Only a confirmed, same-occurrence clock wait can retain a still
              // valid sample. Revocation, cache, pause or identity changes clear it.
              if (future &&
                  bounded &&
                  sameOccurrence &&
                  candidate.published &&
                  candidate.sample.collecting &&
                  previous.availableAt(now)) {
                latest = previous;
                pendingClock = candidate;
              } else {
                latest = candidate;
              }
            }
            publish();
          } catch (error, stack) {
            fail(error, stack);
          }
        }, onError: fail);
      } catch (error, stack) {
        fail(error, stack);
      }
    };

    controller = StreamController<PublicCollectionSample?>(
      onListen: () {
        listen();
        timer = Timer.periodic(const Duration(seconds: 1), (_) => publish());
      },
      onCancel: () async {
        timer?.cancel();
        retry?.cancel();
        await subscription?.cancel();
      },
    );
    return controller.stream;
  }
}
