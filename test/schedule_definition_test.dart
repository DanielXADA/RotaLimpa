import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:coleta_gps/models/collection_route_model.dart';
import 'package:coleta_gps/models/schedule_definition.dart';

void main() {
  final pacote =
      jsonDecode(
            File(
              'docs/firebase/migracao-saobras-uid-2026-10-04.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>;
  final uid = pacote['perfilId'] as String;
  final map = Map<String, dynamic>.from(
    pacote['escalas']['escala_caminhao05_tqs'],
  );
  final vehicle = Map<String, dynamic>.from(pacote['veiculos']['caminhao_05']);
  final course = NeighborhoodCourse.fromMap(
    'sao_bras_v1',
    Map<String, dynamic>.from(pacote['percursos']['sao_bras_v1']),
  );
  List<CollectionRouteModel> materializar(Map<String, dynamic> input) =>
      ScheduleDefinition.fromMap('escala_caminhao05_tqs', input).materializar(
        uid: uid,
        veiculo: vehicle,
        percursos: {'sao_bras_v1': course},
      );
  test(
    'migração real preserva IDs, geometria e identidade da sessão antiga',
    () {
      final antiga = CollectionRouteModel.fromMap(
        jsonDecode(
          File(
            'docs/firebase/saobras-antes-escala-2026-10-03.json',
          ).readAsStringSync(),
        ),
      );
      final nova = materializar(map).single;
      expect(nova.toAssignmentMap(), antiga.toAssignmentMap());
      expect(nova.motoristaUid, uid);
      expect(nova.pontos.length, 13);
      expect(nova.diasSemana, [2, 4, 6]);
      expect(nova.escalaId, 'escala_caminhao05_tqs');
    },
  );
  test('UID da escala é obrigatório e nunca cede para o e-mail', () {
    final s = ScheduleDefinition.fromMap('s', map);
    expect(
      () => s.materializar(
        uid: 'outra-conta',
        veiculo: vehicle,
        percursos: {'sao_bras_v1': course},
      ),
      throwsStateError,
    );
    expect(
      () => ScheduleDefinition.fromMap('s', {...map, 'motoristaUid': ''}),
      throwsFormatException,
    );
  });
  test('trocar caminhão na escala não muda percurso', () {
    final routes =
        ScheduleDefinition.fromMap('s', {
          ...map,
          'veiculoId': 'caminhao_02',
        }).materializar(
          uid: uid,
          veiculo: {'nome': 'Caminhão 02', 'ativo': true},
          percursos: {'sao_bras_v1': course},
        );
    expect(routes.single.veiculo, 'Caminhão 02');
    expect(
      routes.single.pontos.map((p) => p.toMap()),
      materializar(map).single.pontos.map((p) => p.toMap()),
    );
  });
  test('etapas, referências e calendário inválidos são rejeitados', () {
    for (final patch in [
      {
        'etapasJson':
            '[{"ordem":2,"rotaId":"rota_sao_bras_001","percursoId":"sao_bras_v1"}]',
      },
      {
        'rotasIds': ['outra'],
      },
      {'percursosIds': []},
      {
        'diasSemana': [8],
      },
      {'diasSemana': null},
      {'status': 'inventada'},
    ]) {
      expect(
        () => ScheduleDefinition.fromMap('s', {...map, ...patch}),
        throwsFormatException,
      );
    }
  });
  test('geometria inválida e veículo indisponível não abrem operação', () {
    expect(
      () => NeighborhoodCourse.fromMap('x', {
        'bairro': 'X',
        'tempoEstimado': '1h',
        'pontos': [
          {'latitude': 91, 'longitude': 0},
          {'latitude': 0, 'longitude': 0},
        ],
      }),
      throwsFormatException,
    );
    expect(
      () => ScheduleDefinition.fromMap('s', map).materializar(
        uid: uid,
        veiculo: {...vehicle, 'ativo': false},
        percursos: {'sao_bras_v1': course},
      ),
      throwsFormatException,
    );
    expect(
      () => ScheduleDefinition.fromMap(
        's',
        map,
      ).materializar(uid: uid, veiculo: vehicle, percursos: {}),
      throwsFormatException,
    );
  });
}
