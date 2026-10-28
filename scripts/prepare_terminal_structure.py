"""Patch only the initial terminal/line catalog; never publish local draft rules wholesale."""
from pathlib import Path
import argparse

BLOCK = r"""
    // BEGIN terminal-structure-v1
    function terminalStructureAdmin() {
      return admin() && request.auth.token.get('terminalId', '') == ''
        && request.auth.token.get('adminEscopo', 'geral') == 'geral';
    }
    function terminalCatalogReady() {
      return get(/databases/$(database)/documents/configuracao_administrativa/terminais).data.versao == 1;
    }
    function validTerminalCatalog(d, id) {
      return d.keys().hasAll(['nome','codigo','ativo','versao','criadoEm','atualizadoEm'])
        && d.keys().hasOnly(['nome','codigo','ativo','versao','criadoEm','atualizadoEm'])
        && d.nome is string && d.nome.size() > 0 && d.nome.size() <= 100
        && d.codigo is string && d.codigo.matches('[A-Z0-9_-]{2,30}') && id == d.codigo
        && d.ativo == true && d.versao == 1
        && d.criadoEm is timestamp && d.atualizadoEm == request.time;
    }
    function lineCourseExists(d, i) {
      return i >= d.percursosIds.size() || (d.percursosIds[i] is string
        && d.percursosIds[i].size() > 0 && !d.percursosIds[i].matches('.*[/].*')
        && get(/databases/$(database)/documents/percursos/$(d.percursosIds[i])).data.get('arquivado', false) == false);
    }
    function validLineCatalog(d, id) {
      return d.keys().hasAll(['nome','codigo','terminalId','percursosIds','ativo','versao','criadoEm','atualizadoEm'])
        && d.keys().hasOnly(['nome','codigo','terminalId','percursosIds','ativo','versao','criadoEm','atualizadoEm'])
        && d.nome is string && d.nome.size() > 0 && d.nome.size() <= 100
        && d.codigo is string && d.codigo.matches('[A-Z0-9_-]{2,30}')
        && d.terminalId is string && d.terminalId.matches('[A-Z0-9_-]{2,30}')
        && id == d.terminalId + ':' + d.codigo
        && get(/databases/$(database)/documents/terminais/$(d.terminalId)).data.ativo == true
        && d.percursosIds is list && d.percursosIds.size() > 0 && d.percursosIds.size() <= 8
        && d.percursosIds.toSet().size() == d.percursosIds.size()
        && lineCourseExists(d,0) && lineCourseExists(d,1) && lineCourseExists(d,2) && lineCourseExists(d,3)
        && lineCourseExists(d,4) && lineCourseExists(d,5) && lineCourseExists(d,6) && lineCourseExists(d,7)
        && d.ativo == true && d.versao == 1 && d.criadoEm is timestamp && d.atualizadoEm == request.time;
    }
    match /terminais/{id} {
      allow read: if terminalStructureAdmin();
      allow create: if recentAdmin() && terminalStructureAdmin() && terminalCatalogReady()
        && validTerminalCatalog(request.resource.data,id) && request.resource.data.criadoEm == request.time;
      allow update: if recentAdmin() && terminalStructureAdmin() && terminalCatalogReady()
        && validTerminalCatalog(request.resource.data,id)
        && request.resource.data.diff(resource.data).affectedKeys().hasOnly(['nome','atualizadoEm']);
      allow delete: if false;
    }
    match /linhas/{id} {
      allow read: if terminalStructureAdmin();
      allow create: if recentAdmin() && terminalStructureAdmin() && terminalCatalogReady()
        && validLineCatalog(request.resource.data,id) && request.resource.data.criadoEm == request.time;
      allow update: if recentAdmin() && terminalStructureAdmin() && terminalCatalogReady()
        && validLineCatalog(request.resource.data,id)
        && request.resource.data.diff(resource.data).affectedKeys().hasOnly(['nome','percursosIds','atualizadoEm']);
      allow delete: if false;
    }
    // END terminal-structure-v1
"""

def patch(base):
    if 'function recentAdmin()' not in base or 'terminal-structure-v1' in base:
        raise ValueError('Expected published administrative policy without terminal patch; stopped.')
    anchor = '    function ownUser(uid)'
    if base.count(anchor) != 1: raise ValueError('Unexpected source structure; stopped.')
    old = "request.resource.data.cadastro in ['veiculos', 'usuarios', 'percursos', 'escalas', 'cronogramas_publicos']"
    actions = "request.resource.data.acao in ['arquivar', 'restaurar', 'cancelar', 'liberar', 'atribuir', 'publicar', 'retirar']"
    if base.count(old) != 1 or base.count(actions) != 1: raise ValueError('Unexpected audit policy; stopped.')
    base=base.replace(old, old[:-1]+", 'terminais', 'linhas']", 1)
    base=base.replace(actions, actions[:-1]+", 'cadastrar', 'editar']", 1)
    return base.replace(anchor, BLOCK+'\n'+anchor, 1)

if __name__ == '__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source');parser.add_argument('output');args=parser.parse_args()
    Path(args.output).write_text(patch(Path(args.source).read_text(encoding='utf-8')),encoding='utf-8')
    print('Candidate prepared. Nothing published.')
