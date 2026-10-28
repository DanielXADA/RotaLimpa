import 'package:flutter_test/flutter_test.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:coleta_gps/services/firestore_value_comparison.dart';

void main() {
  test('Maps reordered by Firestore keep the same route and scale', () {
    final a = {
      'pontos': [
        {'latitude': 1, 'longitude': 2},
      ],
      'data': Timestamp(10, 12),
    };
    final b = {
      'data': Timestamp(10, 12),
      'pontos': [
        {'longitude': 2.0, 'latitude': 1.0},
      ],
    };
    expect(sameFirestoreValue(a, b), isTrue);
  });
  test('Changed coordinate, stage order and timestamp are detected', () {
    expect(sameFirestoreValue([1, 2], [2, 1]), isFalse);
    expect(sameFirestoreValue({'latitude': 1}, {'latitude': 1.001}), isFalse);
    expect(sameFirestoreValue(Timestamp(10, 12), Timestamp(10, 13)), isFalse);
    expect(sameFirestoreValue({'latitude': 1}, {}), isFalse);
  });
}
