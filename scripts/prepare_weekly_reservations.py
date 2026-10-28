"""Patch mínimo de reservas sobre a fonte publicada, sem deploy automático."""
import re
from pathlib import Path


def patch(base):
    if '// BEGIN weekly-reservations-v1' in base:
        raise ValueError('Reservas já presentes; revise a fonte antes de publicar.')
    if 'function terminalStructureAdmin()' not in base:
        raise ValueError('Instale primeiro o catálogo de terminais.')
    slots = [f'{day}_{shift}' for day in range(1, 8) for shift in ('manha','tarde','noite')]
    checks = ' &&\n        '.join(f"(!('{slot}' in changed) || weeklySlot(before, after, '{slot}', {slot[0]}, '{ {'manha':'Manhã','tarde':'Tarde','noite':'Noite'}[slot[2:]] }'))" for slot in slots)
    keys = str(slots)
    day_checks = ' &&\n        '.join(f'weeklyDay(s, id, {day})' for day in range(1, 8))
    block = '''
    // BEGIN weekly-reservations-v1
    function weeklyReady() {
      return get(/databases/$(database)/documents/configuracao_administrativa/reservas_semanais).data.versao == 1;
    }
    function weeklyOwns(s, data) {
      return (data.tipoRecurso == 'motorista' && s.motoristaUid == data.recursoId)
        || (data.tipoRecurso == 'veiculo' && s.veiculoId == data.recursoId)
        || (data.tipoRecurso == 'linha' && s.linhaId == data.recursoId);
    }
    function weeklyChanged(before, after, s, id, key) {
      let old = before.get('ocupacoes', {}).get(key, '');
      let next = after.ocupacoes.get(key, '');
      return old == next || (
        s.status == 'Ativa' ? ((old == '' || old == id) && next == id)
        : (s.status == 'Cancelada' && old == id && next == '')
      );
    }
    function weeklyDocument(id, before, after) {
      let owner = after.escalaAlteradaId;
      let s = getAfter(/databases/$(database)/documents/escalas/$(owner)).data;
      let shift = s.turno == 'Manhã' ? 'manha' : (s.turno == 'Tarde' ? 'tarde' : 'noite');
      let changed = after.ocupacoes.diff(before.get('ocupacoes', {})).affectedKeys();
      return terminalStructureAdmin() && recentAdmin() && weeklyReady()
        && after.keys().hasOnly(['tipoRecurso', 'recursoId', 'ocupacoes', 'escalaAlteradaId', 'atualizadoEm'])
        && after.tipoRecurso in ['motorista', 'veiculo', 'linha']
        && after.recursoId is string && after.recursoId.size() > 0
        && id == after.tipoRecurso + '_' + after.recursoId
        && after.ocupacoes is map && after.ocupacoes.keys().hasOnly(SLOT_KEYS)
        && after.atualizadoEm == request.time
        && s.get('linhaId', '') != '' && s.status in ['Ativa', 'Cancelada']
        && weeklyOwns(s, after)
        && (before.size() == 0 || (before.tipoRecurso == after.tipoRecurso && before.recursoId == after.recursoId))
        && changed.hasOnly(CHANGED_KEYS)
        && CHANGED_CHECKS;
    }
    function weeklyDay(s, id, day) {
      let shift = s.turno == 'Manhã' ? 'manha' : (s.turno == 'Tarde' ? 'tarde' : 'noite');
      let key = string(day) + '_' + shift;
      return !(day in s.diasSemana) || (
        getAfter(/databases/$(database)/documents/reservas_semanais/$('motorista_' + s.motoristaUid)).data.ocupacoes.get(key, '') == id
        && getAfter(/databases/$(database)/documents/reservas_semanais/$('veiculo_' + s.veiculoId)).data.ocupacoes.get(key, '') == id
        && getAfter(/databases/$(database)/documents/reservas_semanais/$('linha_' + s.linhaId)).data.ocupacoes.get(key, '') == id
      );
    }
    function weeklyScale(id) {
      let s = request.resource.data;
      return s.get('linhaId', '') == '' || (
        terminalStructureAdmin()
        && s.terminalId is string && s.linhaId is string
        && s.diasSemana is list && s.diasSemana.size() > 0 && s.diasSemana.size() <= 7
        && s.diasSemana.toSet().size() == s.diasSemana.size()
        && s.diasSemana.hasOnly([1,2,3,4,5,6,7])
        && s.get('dataColeta', null) == null
        && s.turno in ['Manhã','Tarde','Noite']
        && get(/databases/$(database)/documents/terminais/$(s.terminalId)).data.ativo == true
        && get(/databases/$(database)/documents/linhas/$(s.linhaId)).data.ativo == true
        && get(/databases/$(database)/documents/linhas/$(s.linhaId)).data.terminalId == s.terminalId
        && get(/databases/$(database)/documents/linhas/$(s.linhaId)).data.percursosIds == s.percursosIds
        && getAfter(/databases/$(database)/documents/usuarios/$(s.motoristaUid)).data.terminalId == s.terminalId
        && getAfter(/databases/$(database)/documents/veiculos/$(s.veiculoId)).data.terminalId == s.terminalId
        && (s.status != 'Ativa' || (weeklyReady()
          && getAfter(/databases/$(database)/documents/usuarios/$(s.motoristaUid)).data.escalaAtualId == id
          && getAfter(/databases/$(database)/documents/veiculos/$(s.veiculoId)).data.escalaAtualId == id
          && DAY_CHECKS))
      );
    }
    function weeklyImmutable() {
      return resource.data.get('linhaId', '') == '' || resource.data.status != 'Ativa'
        || (request.resource.data.status in ['Ativa','Cancelada']
          && !request.resource.data.diff(resource.data).affectedKeys().hasAny(
            ['linhaId','terminalId','diasSemana','turno','motoristaUid','veiculoId','percursosIds','rotasIds','etapas','dataColeta']));
    }
    match /reservas_semanais/{id} {
      allow read: if terminalStructureAdmin();
      allow create: if weeklyDocument(id, {}, request.resource.data);
      allow update: if weeklyDocument(id, resource.data, request.resource.data);
      allow delete: if false;
    }
    // END weekly-reservations-v1
'''.replace('SLOT_KEYS', keys).replace('SLOT_CHECKS', checks).replace('CHANGED_KEYS', '[' + ','.join(f"({day} in s.diasSemana ? '{day}_' + shift : '-')" for day in range(1,8)) + ']').replace('CHANGED_CHECKS', ' && '.join(f"weeklyChanged(before, after, s, owner, '{day}_' + shift)" for day in range(1,8))).replace('DAY_CHECKS', day_checks)
    marker = '    function ownUser(uid)'
    if base.count(marker) != 1:
        raise ValueError('Ponto de inserção inesperado.')
    base = base.replace(marker, block + '\n' + marker, 1)
    match = re.search(r'(    match /escalas/\{id\} \{)(.*?)(\n    \})', base, re.S)
    if not match:
        raise ValueError('Bloco de escalas não encontrado.')
    body = match.group(2)
    for action in ('create','update'):
        pattern = rf'(allow {action}: if )(.*?);'
        body, count = re.subn(pattern, lambda m: m.group(1) + '(' + m.group(2) + ') && weeklyScale(id)' + (' && weeklyImmutable()' if action == 'update' else '') + ';', body, count=1, flags=re.S)
        if count != 1:
            raise ValueError('Permissão de escala inesperada.')
    base = base[:match.start(2)] + body + base[match.end(2):]
    line_match = re.search(r'(    match /linhas/\{id\} \{)(.*?)(\n    \})', base, re.S)
    if not line_match:
        raise ValueError('Bloco de linhas não encontrado.')
    line_body, count = re.subn(r'(allow update: if )(.*?);', lambda m: m.group(1) + '(' + m.group(2) + ') && (!request.resource.data.diff(resource.data).affectedKeys().hasAny([\'percursosIds\']) || !exists(/databases/$(database)/documents/reservas_semanais/$(\'linha_\' + id)) || get(/databases/$(database)/documents/reservas_semanais/$(\'linha_\' + id)).data.ocupacoes.size() == 0);', line_match.group(2), count=1, flags=re.S)
    if count != 1:
        raise ValueError('Permissão de alteração da linha inesperada.')
    return base[:line_match.start(2)] + line_body + base[line_match.end(2):]

if __name__ == '__main__':
    import sys
    Path(sys.argv[2]).write_text(patch(Path(sys.argv[1]).read_text(encoding='utf-8-sig')), encoding='utf-8')

