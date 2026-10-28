import 'package:flutter_test/flutter_test.dart';
import 'package:coleta_gps/models/collection_terminal.dart';

void main() {
  test('normaliza código do terminal e preserva identidade', () {
    final t = CollectionTerminal(name: ' Terminal Norte ', code: ' tn-01 ');
    expect(t.id, 'TN-01');
    expect(t.name, 'Terminal Norte');
    expect(t.toMap()['ativo'], isTrue);
    expect(
      () => CollectionTerminal(name: 'Teste', code: '../invalido'),
      throwsFormatException,
    );
  });
  test('linha preserva ordem e não compartilha lista mutável', () {
    final ids = ['bairro1', 'bairro2'];
    final l = CollectionLine(
      terminalId: 'TN',
      name: 'Linha 2',
      code: 'l-02',
      courseIds: ids,
    );
    ids.clear();
    expect(l.courseIds, ['bairro1', 'bairro2']);
    expect(l.toMap()['terminalId'], 'TN');
    expect(l.id, 'TN:L-02');
  });
  test(
    'código da linha é único dentro do terminal e pode existir em outro',
    () {
      CollectionLine line(String terminal) => CollectionLine(
        terminalId: terminal,
        name: 'Linha',
        code: 'L2',
        courseIds: ['p'],
      );
      expect(line('TN').id, isNot(line('TS').id));
      expect(line('TN').id, line('TN').id);
    },
  );
  test('rejeita linhas vazias, repetição e referências inválidas', () {
    for (final ids in <List<String>>[
      [],
      ['p', 'p'],
      ['p/invalido'],
      List.generate(9, (i) => '$i'),
    ]) {
      expect(
        () => CollectionLine(
          terminalId: 'TN',
          name: 'Linha',
          code: 'L2',
          courseIds: ids,
        ),
        throwsFormatException,
      );
    }
  });
}
