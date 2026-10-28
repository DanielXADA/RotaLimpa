"""Prepare a narrowly scoped administrative security update; never publishes."""
from pathlib import Path
import re

FUNCTIONS = '''
    function recentAdmin() {
      return admin() && request.auth.token.get('auth_time', 0) is int
        && request.auth.token.get('auth_time', 0) > 0
        && timestamp.value(request.auth.token.auth_time * 1000) <= request.time
        && request.time - timestamp.value(request.auth.token.auth_time * 1000) <= duration.value(5, 'm');
    }
    function routineAdminUpdate(fields) {
      return admin() && request.resource.data.diff(resource.data).affectedKeys().hasOnly(fields);
    }
    match /configuracao_administrativa/{id} {
      allow read: if admin();
      allow write: if false;
    }
    match /auditoria_administrativa/{id} {
      allow read: if admin();
      allow create: if recentAdmin()
        && request.resource.data.keys().hasOnly(['autorUid', 'cadastro', 'recursoId', 'acao', 'campos', 'criadoEm'])
        && request.resource.data.autorUid == request.auth.uid
        && request.resource.data.cadastro in ['veiculos', 'usuarios', 'percursos', 'escalas', 'cronogramas_publicos']
        && request.resource.data.recursoId is string && request.resource.data.recursoId.size() <= 128
        && request.resource.data.acao in ['arquivar', 'restaurar', 'cancelar', 'liberar', 'atribuir', 'publicar', 'retirar']
        && request.resource.data.campos is list && request.resource.data.campos.size() <= 20
        && request.resource.data.criadoEm == request.time;
      allow update, delete: if false;
    }
'''

def patch(base):
    if 'function recentAdmin()' in base:
        raise ValueError('Security policy already present; review current production source.')
    needle='    function ownUser(uid)'
    assert base.count(needle)==1
    base=base.replace(needle, FUNCTIONS+needle, 1)
    assert base.count("get(/databases/$(database)/documents/usuarios/$(request.auth.uid)).data.tipo == 'motorista';") == 1
    base=base.replace("get(/databases/$(database)/documents/usuarios/$(request.auth.uid)).data.tipo == 'motorista';", "get(/databases/$(database)/documents/usuarios/$(request.auth.uid)).data.tipo == 'motorista'\n        && profile().get('ativo', true) == true && profile().get('arquivado', false) == false;")
    # Separate create/update conditions so published documents cannot be silently changed.
    start=base.index('    match /cronogramas_publicos/{id} {')
    end=base.index('    match /usuarios/{uid} {',start)
    block=base[start:end]
    block=block.replace("['municipioId', 'bairro', 'diasSemana', 'periodo', 'publicado', 'atualizadoEm'])\n        && request.resource.data.municipioId", "['municipioId', 'bairro', 'diasSemana', 'periodo', 'publicado', 'atualizadoEm', 'arquivado'])\n        && request.resource.data.municipioId")
    block=block.replace('      allow create, update: if admin()', "      allow create: if admin() && (request.resource.data.publicado == false || recentAdmin())\n        && schedulePayload();\n      allow update: if admin()\n        && (recentAdmin() || (resource.data.publicado == false && request.resource.data.publicado == false\n          && request.resource.data.get('arquivado', false) == resource.data.get('arquivado', false)))\n        && schedulePayload();\n      function schedulePayload() { return true")
    block=block.replace('&& request.resource.data.atualizadoEm == request.time;', '&& request.resource.data.atualizadoEm == request.time\n        && !(request.resource.data.get(\'arquivado\', false) == true && request.resource.data.publicado == true); }')
    base=base[:start]+block+base[end:]
    start=base.index('    match /usuarios/{uid} {');end=base.index('      match /preferencias/{id}',start)
    block=base[start:end].replace('allow create: if admin() ||','allow create: if recentAdmin() ||').replace('allow update: if admin() ||', "allow update: if recentAdmin() || routineAdminUpdate(['nome', 'telefone', 'atualizadoEm']) ||").replace('allow delete: if admin();','allow delete: if false;')
    base=base[:start]+block+base[end:]
    replacements={
      'escalas': "allow create: if admin() && request.resource.data.status == 'Rascunho';\n      allow update: if (recentAdmin() && (request.resource.data.status != 'Ativa' || (getAfter(/databases/$(database)/documents/usuarios/$(request.resource.data.motoristaUid)).data.get('ativo', true) == true && getAfter(/databases/$(database)/documents/usuarios/$(request.resource.data.motoristaUid)).data.get('arquivado', false) == false && getAfter(/databases/$(database)/documents/veiculos/$(request.resource.data.veiculoId)).data.ativo == true))) || (admin() && resource.data.status == 'Rascunho' && request.resource.data.status == 'Rascunho' && request.resource.data.get('arquivado', false) == resource.data.get('arquivado', false));\n      allow delete: if false;",
      'percursos': "allow list: if admin();\n      allow create: if admin() && request.resource.data.get('liberadoOperacao', false) == false && request.resource.data.get('arquivado', false) == false;\n      allow update: if recentAdmin() || (admin() && resource.data.get('liberadoOperacao', false) == false && request.resource.data.get('liberadoOperacao', false) == false && request.resource.data.get('arquivado', false) == resource.data.get('arquivado', false));\n      allow delete: if false;",
      'veiculos': "allow list: if admin();\n      allow create: if admin() && request.resource.data.ativo == true && request.resource.data.get('arquivado', false) == false && request.resource.data.get('escalaAtualId', '') == '';\n      allow update: if recentAdmin() || routineAdminUpdate(['placa', 'modelo', 'capacidade', 'atualizadoEm']);\n      allow delete: if false;",
      'rotas': 'allow create, update: if recentAdmin();\n      allow delete: if false;'
    }
    for name, rules in replacements.items():
        start=base.index('    match /'+name+'/{id} {');end=base.index('    match /',start+10)
        block=base[start:end]
        old='allow list, write: if admin();' if name in ['percursos','veiculos'] else 'allow write: if admin();'
        assert old in block,name
        base=base[:start]+block.replace(old,rules)+base[end:]
    return base

if __name__=='__main__':
    import argparse
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source');parser.add_argument('candidate')
    args=parser.parse_args()
    source=Path(args.source).read_text(encoding='utf-8')
    Path(args.candidate).write_text(patch(source),encoding='utf-8')
    print('Candidate prepared. No production rules changed.')
