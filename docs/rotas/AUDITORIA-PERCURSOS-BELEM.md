# Auditoria dos percursos de Belém — 04/10/2026

## Resultado

A referência Pedreira → Marco → Canudos contém oito trechos e 78 segmentos. Os pontos de encontro entre os oito trechos coincidem. Todos os 78 segmentos foram encontrados nas vias correspondentes do cadastro OSM consultado, com direção compatível com o campo oneway. Distância aproximada: 4,1 km.

Foi calculada uma ligação de deslocamento de Canudos até o primeiro ponto cadastrado de São Brás, com 1.397,9 m. A sequência de vias retornada foi Avenida Cipriano Santos → Travessa Francisco Monteiro → Avenida Ceará → Avenida Governador José Malcher → Avenida José Bonifácio.

Referência anterior e ligação totalizam aproximadamente 5,5 km, sem incluir o percurso de coleta de São Brás. A ligação está identificada como deslocamento, não como trecho de coleta. O roteador usa perfil de automóvel; isso não comprova acesso de caminhão.

A saída ajustada está a aproximadamente 0,06 m do último ponto de Canudos. A chegada ajustada está a aproximadamente 15,7 m do primeiro ponto cadastrado de São Brás. Esse afastamento permanece explícito: não foi acrescentada uma linha artificial nem alterada a geometria ativa.

## Pendências para operação

- Modelo ou medidas do Caminhão 05: usuário informou em 04/10/2026 que ainda não sabe. Altura, largura, comprimento e peso máximo continuam desconhecidos.
- Duas relações de restrição de conversão tocam vias utilizadas pela referência: 13343085 e 13328297, ambas no_left_turn. A presença dessas relações não significa violação do percurso; a sequência de conversões e suas exceções ainda precisa de revisão.
- Conferir sinalização, obras, largura útil e condições de manobra em campo.
- Confirmar o ponto de entrada e o percurso de São Brás. Os 13 pontos atuais são esparsos e não constituem comprovação de trajeto legal ou de cobertura integral.
- Confirmar os pontos de coleta e a divisão dos trechos por bairro. Uma linha atravessando bairros não comprova atendimento de todas as ruas.

Não foram identificadas tags explícitas de limite de peso, altura ou acesso hgv nas vias selecionadas. Ausência de tag não significa ausência de restrição. A auditoria de oneway verifica direção de cada segmento; não valida automaticamente todas as conversões, restrições condicionais ou exceções operacionais.

O tempo de 149,5 segundos retornado pelo motor para a ligação é um cálculo de automóvel sem coleta. Não foi convertido em previsão de chegada nem em horário da escala.

## Artefatos

- `revisao-percurso-belem.html`: desenho geográfico esquemático, legenda e pendências; funciona sem dependências externas.
- `belem-planejamento-com-saobras.geojson`: referência original, deslocamento calculado e pontos atuais de São Brás, em camadas distintas.
- `resultado-auditoria-2026-10-04.json`: resultados por segmento, ajustes de coordenadas e relações a revisar.
- `belem-vias-auditoria-2026-10-04.json`: apenas as vias, nós e relações relevantes do OSM, cerca de 70 KB.
- `canudos-saobras-osrm-2026-10-04.json`: resposta original do roteador.

Os arquivos brutos OSM ficaram em D:\Desenvolvimento\backups\auditoria-percurso-2026-10-04, para não adicionar cerca de 24 MB ao projeto. Extração reproduzível: tool/extrair-vias-auditoria.ps1. Auditoria: tool/auditar-percursos-belem.mjs. Desenho: tool/desenhar-revisao-belem.mjs.

## Fontes e método

Dados geográficos © OpenStreetMap contributors, consultados pela API oficial em 04/10/2026. Comparação de pares de nós com tolerância de 1,5 m, respeitando oneway yes/1/true/-1 e rotatória quando não houver oneway explícito. Consulta OSRM em https://routing.openstreetmap.de/routed-car/route/v1/driving/ com geometry GeoJSON completo, passos e nós. A resposta não informa a data da extração do grafo; data da consulta não equivale a data de atualização de todas as vias.

Documentação: https://project-osrm.org/docs/v5.24.0/api/ e https://wiki.openstreetmap.org/wiki/Restrictions. Licença/atribuição: https://www.openstreetmap.org/copyright.

## Validação e implantação

Scripts executados e resultado conferido: oito trechos, 78 segmentos compatíveis e sete encontros sem lacuna. JSON/GeoJSON gerados e ligação conferida contra os pontos de origem e destino. Código do aplicativo, APK, Firebase, regras, calendário e atribuições não foram alterados nesta etapa. Os 126 testes do aplicativo da etapa anterior não foram repetidos porque não houve mudança no aplicativo.

Estado: revisão do mapa concluída dentro desses limites; liberação operacional pendente. A escala real continua contendo somente São Brás.

## Conversões e geometria atual — continuação em 04/10/2026

Foram comparadas localmente as 77 transições entre os 78 segmentos da referência, incluindo os sete encontros entre trechos. Nenhuma sequência coincide com uma proibição identificada nos dados fornecidos. Foram incluídas as vias de origem/destino das relações na extração OSM, além das ruas próximas aos pontos de São Brás. Relações condicionais, exceções e via-way exigem revisão quando aplicáveis; ausência de conflito no cadastro não comprova sinalização atual nem liberação para caminhão.

As duas relações antes destacadas envolvem entrada de Almirante Barroso ou Duque de Caxias para Vileta. A referência atravessa essas vias seguindo Vileta; não executa essas entradas proibidas. Outras relações de João Paulo II também não correspondem às saídas percorridas na referência.

Os 13 pontos de São Brás foram analisados localmente, com projeção sobre a via viária mais próxima e amostragem das ligações retas a intervalos de até 20 m. Cinco das 12 ligações têm amostras afastadas mais de 30 m da via mais próxima:

| Pontos | Maior afastamento amostrado |
| --- | --- |
| 1 → 2 | 35,3 m |
| 3 → 4 | 30,4 m |
| 5 → 6 | 69,5 m |
| 8 → 9 | 71,0 m |
| 9 → 10 | 56,5 m |

Essa amostragem diagnostica a linha reta atual; não calcula um caminho legal nem escolhe automaticamente a rua correta. A identificação da via mais próxima pode apontar acesso de serviço e não garante adequação para coleta. O aplicativo hoje densifica a linha reta entre pontos em GeoRoutingService.detalharRota; densificar não corrige o traçado para seguir ruas. Consequência potencial: indicadores de progresso/desvio associados a uma geometria que corta quadras. A geometria operacional não foi alterada, preservando sessões e históricos existentes.

Artefatos adicionais: resultado-conversoes-saobras-2026-10-04.json, saobras-ajustes-indicativos.geojson e revisao-saobras.html. Scripts locais: tool/auditar-conversoes-saobras.mjs, tool/lib/road_audit.mjs e tool/desenhar-revisao-saobras.mjs.

Sete testes do auditor local aprovados: direção, proibição por sequência e nó, only-turn, exceções, via-way, retorno e projeção geométrica. São verificações das ferramentas de planejamento; os 126 testes do aplicativo continuam sendo os da etapa anterior.

A tentativa de consultar os 13 pontos no roteador público routing.openstreetmap.de foi bloqueada pela revisão automática por compartilhamento externo sem autorização específica. A consulta não foi executada. Recalcular esses pontos nesse serviço requer autorização do usuário; toda a análise acima usou apenas os dados OSM locais.

## Proposta OSRM autorizada — 04/10/2026

O usuário autorizou explicitamente: “Autorizo enviar os 13 pontos de São Brás ao OSRM para calcular o percurso pelas ruas.” A consulta antes bloqueada foi então executada em routing.openstreetmap.de, perfil de automóvel, mantendo a ordem dos 13 pontos, com continue_straight=true. A resposta retornou código Ok, 12 ligações, 230 coordenadas na geometria e distância de 7.619,5 m.

A geometria atual soma aproximadamente 2.163 m em linhas retas. O resultado pelas ruas é cerca de 3,52 vezes maior. Essa diferença reúne desvios pela rede viária, ordenação dos pontos e escolhas de acesso do roteador; não demonstra isoladamente otimização ou qualidade para coleta. Não foi aplicado reordenamento automático, pois os pontos podem ter uma sequência operacional ainda não confirmada.

Os pontos 7 e 11 foram ajustados em 40,5 m e 30,2 m, respectivamente. O ponto 7 foi associado a Vila Cardoso de Brito; o ponto 11 a uma via sem nome. Esses resultados precisam de confirmação. A proposta também utiliza alamedas e passagens; o perfil de automóvel não comprova acesso ou capacidade de manobra do Caminhão 05.

Validação da resposta: 13 pontos retornados, 12 ligações, coordenadas finitas dentro de limites geográficos e extremos da geometria compatíveis com os pontos ajustados em até 2 m. Os tempos de automóvel não foram adotados como previsão de coleta.

Artefatos: proposta-saobras.html (comparação visual), saobras-proposta-pelas-ruas.geojson (geometrias atual e calculada separadas), proposta-saobras-resultado.json (ajustes e ruas por ligação), consulta-osrm-saobras-autorizada.json (escopo autorizado e execução). Preparação reproduzível em tool/preparar-proposta-saobras.mjs.

A consulta autorizada resolveu o bloqueio anterior para essa finalidade. O percurso continua sendo proposta: nenhum cadastro, regra, sessão, histórico, APK ou geometria ativa foi substituído. Antes de implantar uma nova versão, confirmar se os 13 pontos representam atendimento real ou apenas desenho de teste, revisar os acessos e obter os dados do caminhão.
