"""Acrescenta somente os canais de alertas reais à base atual, sem publicar."""
from pathlib import Path
import sys

def patch(base, addition):
    marker = 'match /databases/{database}/documents {'
    assert base.count(marker) == 1, 'Estrutura inesperada: revisão manual necessária.'
    for collection in ['vinculos_acompanhamento', 'vinculos_moradores', 'acompanhamento_publico']:
        assert 'match /' + collection + '/' not in base, 'Canal existente: revisão manual necessária.'
    return base.replace(marker, marker + '\n' + addition, 1)

if __name__ == '__main__':
    base, addition, output = map(Path, sys.argv[1:4])
    output.write_text(patch(base.read_text(encoding='utf-8'), addition.read_text(encoding='utf-8')), encoding='utf-8')
