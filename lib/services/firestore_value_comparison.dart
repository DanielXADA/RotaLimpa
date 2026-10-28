/// Compare Firestore values without depending on map insertion order.
bool sameFirestoreValue(Object? a, Object? b) {
  if (a is Map && b is Map) {
    return a.length == b.length &&
        a.keys.every(
          (key) => b.containsKey(key) && sameFirestoreValue(a[key], b[key]),
        );
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!sameFirestoreValue(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}
