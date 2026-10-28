import 'package:flutter_test/flutter_test.dart';
import 'package:coleta_gps/services/admin_management_service.dart';

void main() {
  test('cadastro em escala ativa não pode ser arquivado', () {
    final scale = {
      'status': 'Ativa',
      'veiculoId': 'truck',
      'motoristaUid': 'driver',
      'percursosIds': ['course'],
    };
    for (final item in [
      ('veiculos', 'truck'),
      ('usuarios', 'driver'),
      ('percursos', 'course'),
    ]) {
      expect(
        AdminManagementPolicy.archiveBlock(
          item.$1,
          item.$2,
          {'tipo': 'motorista'},
          [scale],
          [],
        ),
        isNotNull,
      );
    }
  });
  test(
    'coleta em andamento impede remoção e cancelamento exige escala separada',
    () {
      expect(
        AdminManagementPolicy.archiveBlock(
          'veiculos',
          'truck',
          {'nome': 'Caminhão 05'},
          [],
          [
            {'veiculoId': 'Caminhão 05', 'status': 'coletando'},
          ],
        ),
        isNotNull,
      );
      expect(
        AdminManagementPolicy.archiveBlock(
          'escalas',
          'scale',
          {'status': 'Ativa'},
          [],
          [],
        ),
        isNotNull,
      );
    },
  );
  test('restauração não publica ou libera percurso', () {
    expect(
      AdminManagementPolicy.archivePatch('cronogramas_publicos', restore: true),
      {'arquivado': false, 'publicado': false},
    );
    expect(AdminManagementPolicy.archivePatch('percursos', restore: true), {
      'arquivado': false,
      'liberadoOperacao': false,
    });
    expect(
      AdminManagementPolicy.archivePatch('escalas', restore: true)['status'],
      'Rascunho',
    );
  });
  test('cadastro livre pode ser arquivado sem apagar histórico', () {
    expect(
      AdminManagementPolicy.archiveBlock(
        'veiculos',
        'truck',
        {'nome': 'Caminhão 05'},
        [],
        [
          {'veiculoId': 'Caminhão 05', 'status': 'concluido'},
        ],
      ),
      isNull,
    );
    expect(AdminManagementPolicy.archivePatch('veiculos', restore: false), {
      'arquivado': true,
      'ativo': false,
    });
  });
  test('gestão de motoristas não altera cidadãos ou administradores', () {
    for (final kind in ['cidadao', 'admin']) {
      expect(
        AdminManagementPolicy.archiveBlock(
          'usuarios',
          'u',
          {'tipo': kind},
          [],
          [],
        ),
        isNotNull,
      );
    }
  });
}
