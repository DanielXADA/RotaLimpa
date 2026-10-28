import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:coleta_gps/services/neighborhood_course_service.dart';

void main() {
  test(
    'successful queries are reused; source and identifying header are explicit',
    () async {
      var calls = 0;
      final service = NeighborhoodCourseService(
        host: 'overpass.private.coffee',
        client: MockClient((request) async {
          calls++;
          expect(request.url.host, 'overpass.private.coffee');
          expect(request.headers['User-Agent'], contains('RotaLimpa/'));
          return http.Response(
            jsonEncode({
              'elements': [
                {'id': 1},
              ],
              'osm3s': {'timestamp_osm_base': '2026-06-01T00:00:00Z'},
            }),
            200,
          );
        }),
      );
      addTearDown(service.close);
      expect(await service.query('same area'), hasLength(1));
      expect(await service.query('same area'), hasLength(1));
      expect(calls, 1);
      expect(service.mapUpdatedAt, DateTime.utc(2026, 6));
    },
  );
  test('406 identifies refusal and does not retry or cache it', () async {
    var calls = 0;
    final service = NeighborhoodCourseService(
      client: MockClient((_) async {
        calls++;
        return http.Response('refused', 406);
      }),
    );
    addTearDown(service.close);
    for (var i = 0; i < 2; i++) {
      await expectLater(
        service.query('area'),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('406'),
          ),
        ),
      );
    }
    expect(calls, 2);
  });
  test('429 enforces pause and prevents immediate repeated requests', () async {
    var calls = 0;
    final service = NeighborhoodCourseService(
      client: MockClient((_) async {
        calls++;
        return http.Response('busy', 429);
      }),
    );
    addTearDown(service.close);
    await expectLater(service.query('area'), throwsFormatException);
    await expectLater(service.query('area'), throwsFormatException);
    expect(calls, 1);
    expect(service.retryAfter, isNotNull);
  });
  test('invalid and partial responses are never cached', () async {
    var calls = 0;
    final service = NeighborhoodCourseService(
      client: MockClient((_) async {
        calls++;
        return http.Response(
          calls == 1
              ? '<html>error</html>'
              : '{"elements":[],"remark":"timeout"}',
          200,
        );
      }),
    );
    addTearDown(service.close);
    await expectLater(service.query('area'), throwsFormatException);
    await expectLater(service.query('area'), throwsFormatException);
    expect(calls, 2);
  });
  test('unknown sources are rejected', () {
    expect(
      () => NeighborhoodCourseService(host: 'untrusted.example'),
      throwsArgumentError,
    );
  });
}
