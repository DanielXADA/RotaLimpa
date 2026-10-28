import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:coleta_gps/features/citizen/data/public_collection_sample.dart';
import 'package:coleta_gps/features/citizen/data/approved_collection_publisher.dart';
import 'package:coleta_gps/features/citizen/domain/collection_approach.dart';
import 'package:coleta_gps/features/citizen/domain/citizen_approach_session.dart';

void main() {
  final now = DateTime.utc(2026, 10, 5, 15);
  Map<String, dynamic> data({
    int age = 0,
    double longitude = -48.498,
    String session = 's1',
    String passId = 'p1',
  }) => {
    'municipioId': 1501402,
    'sessaoId': session,
    'passagemId': passId,
    'ruaId': 'street1',
    'revisao': 'v1',
    'latitude': -1.45,
    'longitude': longitude,
    'precisao': 3.0,
    'observadoEm': Timestamp.fromDate(now.subtract(Duration(seconds: age))),
    'atualizadoEm': Timestamp.fromDate(now),
    'status': 'coletando',
    'publicado': true,
  };
  test('Pausa e encerramento informam estado sem permitir alerta ou mapa', () {
    for (final status in ['pausado', 'concluido']) {
      final sample = PublicCollectionSample.fromMap({
        ...data(),
        'status': status,
      });
      expect(sample.statusAvailableAt(now), isTrue);
      expect(sample.availableAt(now), isFalse);
      expect(
        sample.statusAvailableAt(now.add(const Duration(minutes: 1))),
        isFalse,
      );
      expect(
        PublicCollectionSample.fromMap({
          ...data(),
          'status': status,
          'publicado': false,
        }).statusAvailableAt(now),
        isFalse,
      );
    }
  });
  final pass = CollectionStreetPass(
    id: 'p1',
    streetId: 'street1',
    revision: 'v1',
    collecting: true,
    geometry: const [LatLng(-1.45, -48.5), LatLng(-1.45, -48.49)],
  );
  MatchedCollectionPosition citizen(DateTime at) => MatchedCollectionPosition(
    position: const LatLng(-1.45, -48.497),
    accuracy: 3,
    observedAt: at,
    passId: 'p1',
    streetId: 'street1',
    revision: 'v1',
    confirmed: true,
  );
  PublicCollectionSample sample({
    int age = 0,
    double longitude = -48.498,
    String session = 's1',
    String passId = 'p1',
  }) => PublicCollectionSample.fromMap(
    data(age: age, longitude: longitude, session: session, passId: passId),
  );
  test('contrato admite somente campos públicos, município e GPS válidos', () {
    expect(sample().availableAt(now), true);
    for (final patch in <Map<String, dynamic>>[
      {'email': 'privado@example.com'},
      {'motoristaUid': 'driver'},
      {'cpf': '123'},
      {'rotaId': 'private'},
      {'municipioId': 1},
      {'precisao': 0},
      {'precisao': 16},
      {'latitude': 91},
      {'longitude': double.nan},
      {'status': 'fake'},
      {'observadoEm': '2026-10-05'},
      {'sessaoId': ''},
      {'ruaId': 'a/b'},
    ]) {
      expect(
        () => PublicCollectionSample.fromMap({...data(), ...patch}),
        throwsFormatException,
      );
    }
    final missing = data()..remove('precisao');
    expect(
      () => PublicCollectionSample.fromMap(missing),
      throwsFormatException,
    );
  });
  test('atraso de transporte e GPS muito futuro rejeitados', () {
    expect(() => sample(age: 31), throwsFormatException);
    expect(() => sample(age: -3), throwsFormatException);
  });
  test('relógio 17 ms adiantado não invalida o contrato nem antecipa GPS', () {
    final observed = now.add(const Duration(milliseconds: 17));
    final received = PublicCollectionSample.fromMap({
      ...data(),
      'observadoEm': Timestamp.fromDate(observed),
    });
    expect(received.availableAt(now), isFalse);
    expect(received.availableAt(observed), isTrue);
    expect(
      received.availableAt(observed.add(const Duration(seconds: 31))),
      isFalse,
    );
  });
  test('margem de relógio é limitada a dois segundos', () {
    expect(sample(age: -2).availableAt(now), isFalse);
    expect(
      sample(age: -2).availableAt(now.add(const Duration(seconds: 2))),
      isTrue,
    );
    expect(
      () => PublicCollectionSample.fromMap({
        ...data(),
        'observadoEm': Timestamp.fromDate(
          now.add(const Duration(milliseconds: 2001)),
        ),
      }),
      throwsFormatException,
    );
  });
  test(
    'sem atualizações, expira; pausa, término e retirada ficam indisponíveis',
    () {
      expect(sample().availableAt(now.add(const Duration(seconds: 31))), false);
      for (final patch in <Map<String, dynamic>>[
        {'status': 'pausado'},
        {'status': 'concluido'},
        {'publicado': false},
      ]) {
        expect(
          PublicCollectionSample.fromMap({
            ...data(),
            ...patch,
          }).availableAt(now),
          false,
        );
      }
    },
  );
  test('duas amostras públicas chegam ao avaliador sem exposição privada', () {
    final session = CitizenApproachSession();
    session.accept(sample(age: 5, longitude: -48.4983), now);
    expect(
      session.takeAlert(pass: pass, citizen: citizen(now), now: now),
      false,
    );
    session.accept(sample(), now);
    expect(
      session.evaluate(pass: pass, citizen: citizen(now), now: now).eligible,
      true,
    );
    expect(
      session.takeAlert(pass: pass, citizen: citizen(now), now: now),
      true,
    );
    expect(
      session.takeAlert(pass: pass, citizen: citizen(now), now: now),
      false,
    );
    session.accept(sample(), now); // Repetição não destrói o avanço.
    session.accept(sample(age: 2, longitude: -48.4982), now); // Fora de ordem.
    expect(
      session.evaluate(pass: pass, citizen: citizen(now), now: now).eligible,
      true,
    );
  });
  test(
    'troca de sessão/passagem e perda de fonte exigem duas amostras novas',
    () {
      final session = CitizenApproachSession();
      session.accept(sample(age: 5, longitude: -48.4983), now);
      session.accept(sample(session: 's2'), now);
      expect(
        session.evaluate(pass: pass, citizen: citizen(now), now: now).eligible,
        false,
      );
      session.accept(sample(passId: 'p2'), now);
      expect(
        session.evaluate(pass: pass, citizen: citizen(now), now: now).eligible,
        false,
      );
      session.disconnect();
      session.accept(sample(), now);
      expect(
        session.takeAlert(pass: pass, citizen: citizen(now), now: now),
        false,
      );
      session.accept(null, now);
      expect(
        session.evaluate(pass: pass, citizen: citizen(now), now: now).status,
        ApproachStatus.unavailable,
      );
    },
  );
  test('relógio expira acompanhamento mesmo sem novo snapshot', () {
    final session = CitizenApproachSession();
    session.accept(sample(age: 5, longitude: -48.4983), now);
    session.accept(sample(), now);
    final later = now.add(const Duration(seconds: 31));
    expect(
      session.evaluate(pass: pass, citizen: citizen(later), now: later).status,
      ApproachStatus.unavailable,
    );
  });
  test(
    'publicador gera campos mínimos e tempo do servidor, rejeita ponto antigo',
    () {
      final current = sample().sample;
      final payload = ApprovedCollectionPublisher.payload(
        current,
        CollectionPublicationStatus.collecting,
        now,
      );
      expect(payload.keys.toSet(), PublicCollectionSample.fields);
      expect(payload['atualizadoEm'], isA<FieldValue>());
      expect(
        () => ApprovedCollectionPublisher.payload(
          current,
          CollectionPublicationStatus.completed,
          now,
        ),
        throwsFormatException,
      );
      expect(
        () => ApprovedCollectionPublisher.payload(
          current,
          CollectionPublicationStatus.collecting,
          now.add(const Duration(seconds: 31)),
        ),
        throwsFormatException,
      );
    },
  );
  test(
    'avanço lento acumula evidência em janela recente, sem depender de uma leitura isolada',
    () {
      final session = CitizenApproachSession();
      for (var index = 0; index < 4; index++) {
        final at = now.subtract(Duration(seconds: 15 - index * 5));
        session.accept(
          PublicCollectionSample.fromMap({
            ...data(longitude: -48.498 + index * 0.000025),
            'observadoEm': Timestamp.fromDate(at),
            'atualizadoEm': Timestamp.fromDate(at),
          }),
          at,
        );
      }
      expect(
        session.evaluate(pass: pass, citizen: citizen(now), now: now).eligible,
        true,
      );
    },
  );
}
