# Mapa do cidadão — Belém completo

Implementado em 04/10/2026: o painel Minha Coleta recebeu o botão Ver mapa de Belém. A nova tela mostra o território municipal, incluindo distritos e ilhas, com contorno verde, enquadramento inicial de toda a extensão e botão Ver todo o município.

## Limite e leveza

Fonte oficial: API de Malhas Geográficas do IBGE, município 1501402. GeoJSON simplificado incluído em assets/maps/belem-municipio.geojson, aproximadamente 6 KB, com um polígono e 283 coordenadas. Não foi instalada biblioteca nova. O limite é carregado localmente e reutilizado; o mapa de fundo Google continua dependendo do serviço de mapas e de conectividade.

A consulta não especificou periodo; utiliza a versão padrão da API. Os metadados retornados não explicitam o ano. A data de obtenção não deve ser apresentada como ano de atualização territorial. Origem, hash e extensão registrados em docs/maps/belem-limite-origem.json; metadados originais em docs/maps/belem-ibge-metadados.json.

Documentação: https://servicodados.ibge.gov.br/api/docs/malhas?versao=3. Identificação do município: https://www.ibge.gov.br/cidades-e-estados/pa/belem.html.

## Comportamento e limites

A câmera inicia no centro da extensão da malha e enquadra seus extremos, preservando ilhas e distritos. O centro da câmera é limitado ao retângulo dessa extensão. Zoom entre 8 e 19, rotação e inclinação desativadas. Áreas vizinhas continuam visíveis nas bordas: o Google Maps não recorta a imagem pelo polígono municipal. A tela explica isso.

O modelo aceita Polygon e MultiPolygon, preserva buracos e rejeita outra municipalidade, contornos abertos ou coordenadas inválidas. Se o limite não carregar, exibe nova tentativa; não abre um mapa sem restrição.

O mapa é geográfico nesta etapa. O contorno não representa cobertura de coleta, e não foram desenhados caminhões fictícios. A vinculação do endereço do cidadão a uma escala e a consulta de veículos reais permanecem pendentes. O mapa não utiliza a posição pessoal do aparelho, não solicita GPS e não altera localização real.

O restante do painel ainda possui textos e notificações demonstrativos da versão anterior, como o horário fixo de 19:30 e o indicador de caminhão ativo. Eles não foram integrados a dados reais nesta etapa e precisam ser substituídos na próxima revisão do painel.

## Validação

141 testes Flutter aprovados e análise estática sem problemas. Seis novos testes cobrem extensão municipal incluindo área urbana/Mosqueiro/Outeiro/Cotijuba, múltiplos polígonos e buracos, dados inválidos, câmera restrita sem GPS, nova tentativa após falha e navegação pelo painel.

Conferência visual no MuMu com entrada temporária apenas na tela de mapa, sem trocar conta ou editar perfil: mapa de fundo carregou, contorno apareceu, território completo enquadrado, Mosqueiro, Cotijuba e região do Combu visíveis. Controles de zoom e enquadramento acionados. Essa entrada isolada foi substituída pelo APK normal com a integração no painel.

Evidências: D:\Desenvolvimento\temporarios\mapa-cidadao.png e mapa-cidadao.xml. Logs: mapa-cidadao-suite.log, mapa-cidadao-fixture-build.log e mapa-cidadao-build.log. Backup anterior: D:\Desenvolvimento\backups\mapa-cidadao-2026-10-04.

Nenhuma regra, conta, perfil, escala, geometria de motorista ou dado de produção foi alterado. Na conferência final, a conta conectada abriu o painel do cidadão; nenhum login ou perfil foi alterado por esta implementação. O acesso normal ao mapa é pelo painel do cidadão, em Ver mapa de Belém; sua navegação foi validada por teste de tela automatizado.

Conferência final adicional no APK normal: a conta de cidadão conectada abriu Minha Coleta; o botão Ver mapa de Belém foi acionado e a tela municipal abriu. Evidências: mapa-restauracao.xml e mapa-cidadao-normal.xml/png. A implementação não alterou o login ou perfil.

Atualização de 05/10/2026: login real e mapa confirmados no pacote independente do cidadão. Os textos e notificações demonstrativos foram retirados; a revisão está em `docs/CIDADAO-PAINEL-VALIDACAO.md`.
