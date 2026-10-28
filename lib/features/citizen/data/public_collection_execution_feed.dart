import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'collection_execution_event.dart';

class PublicCollectionExecutionFeed {
  PublicCollectionExecutionFeed({FirebaseFirestore? firestore})
    : _firestore = firestore;

  final FirebaseFirestore? _firestore;

  Stream<CollectionExecutionEvent?> watch(String publicId) {
    if (publicId.isEmpty || publicId.length > 128 || publicId.contains('/')) {
      return Stream.error(
        const FormatException('Identificador público inválido.'),
      );
    }
    StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? subscription;
    Timer? retry;
    var retrySeconds = 1;
    late final StreamController<CollectionExecutionEvent?> controller;
    late void Function() listen;
    listen = () {
      if (controller.isClosed) return;
      unawaited(subscription?.cancel());
      final snapshots = (_firestore ?? FirebaseFirestore.instance)
          .collection('execucoes_coleta')
          .doc(publicId)
          .snapshots(includeMetadataChanges: true);
      subscription = snapshots.listen(
        (snapshot) {
          retrySeconds = 1;
          try {
            if (!snapshot.exists ||
                snapshot.metadata.isFromCache ||
                snapshot.metadata.hasPendingWrites) {
              controller.add(null);
            } else {
              controller.add(
                CollectionExecutionEvent.fromMap(snapshot.data()!),
              );
            }
          } catch (_) {
            controller.add(null);
          }
        },
        onError: (_) {
          controller.add(null);
          retry?.cancel();
          retry = Timer(Duration(seconds: retrySeconds), listen);
          if (retrySeconds < 30) retrySeconds *= 2;
        },
      );
    };
    controller = StreamController<CollectionExecutionEvent?>(
      onListen: listen,
      onCancel: () async {
        retry?.cancel();
        await subscription?.cancel();
      },
    );
    return controller.stream;
  }
}
