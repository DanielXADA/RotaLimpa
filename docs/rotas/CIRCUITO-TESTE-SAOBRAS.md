# Circuito de teste de São Brás — 04/10/2026

O usuário confirmou que os 13 pontos anteriores foram usados apenas para desenhar uma rota de teste. Foi criado um novo circuito local, sem preservar esses pontos como locais de coleta obrigatórios.

## Novo desenho

Circuito de aproximadamente 1.031 metros, 29 coordenadas, pela sequência Avenida Gentil Bittencourt → Travessa Barão de Mamoré → Avenida Conselheiro Furtado → Avenida José Bonifácio. Retorna ao início. Foram comparadas duas orientações possíveis do circuito; escolhida a dirigida mais curta, de aproximadamente 1,03 km, evitando voltas desnecessárias da alternativa de aproximadamente 2,78 km.

A busca usa apenas essas vias nomeadas e classes viárias adequadas à referência, rejeitando service e restrições explícitas de acesso private/no/destination/delivery/customers, proibição motor_vehicle/hgv e condicionais. Os sentidos e conversões foram comparados com a cópia OSM disponível, incluindo o fechamento do circuito. Nenhum conflito foi identificado nos dados usados. Isso não valida o veículo, sinalização atual, obras ou cobertura de coleta.

Não houve nova consulta externa. A geometria foi construída sobre os dados OSM já baixados. Arquivos: saobras-circuito-teste-v1.json, saobras-circuito-teste-v1.geojson e circuito-teste-saobras.html. Gerador: tool/criar-circuito-teste-saobras.mjs.

## Simulação e testes

O serviço GeoRoutingService usado pelo aplicativo densificou a geometria em 69 pontos. A simulação isolada no MuMu percorreu esses pontos e chegou a 100%, 69/69 validados, sem salto indevido de progresso. A tela e a evidência visual foram conferidas.

Quatro novos testes Flutter verificaram fechamento e geometria finita, avanço do percurso até 100%, posição distante sem validação indevida e pausa/retomada da tela. A suíte completa passou com 130 testes. Após um ajuste de formatação na ferramenta, análise estática limpa e teste de pausa/retomada repetido com aprovação.

A simulação é uma ferramenta isolada: utiliza o cálculo geográfico do aplicativo, um desenho esquemático e posições virtuais. Não inicializa Firebase, GPS real, fila offline ou armazenamento de coleta. Não valida rastreamento físico nem toda a integração do mapa principal. A pausa/retomada foi verificada no teste de tela; no MuMu foi conferida a execução até 100%.

Evidência: D:\Desenvolvimento\temporarios\circuito-teste.png e circuito-teste.xml. Suíte: circuito-teste-suite.log. Registro com hash da geometria: saobras-circuito-teste-validacao.json. Regerar o circuito redefine a validação do aparelho como pendente; mudanças futuras precisam de nova conferência.

## Preservação e próximos passos

A ferramenta de simulação foi instalada temporariamente no MuMu e depois substituída pelo APK normal. Instalação preservando dados. A entrada Minha escala e o login foram conferidos após restauração. Nenhuma regra, atribuição, geometria operacional, sessão ou histórico de produção foi alterado.

O novo circuito permanece separado da escala real. Próximo passo: disponibilizar esse percurso como opção explícita de teste no aplicativo, mantendo a simulação separada das operações reais. Para uma rota operacional, definir cobertura e pontos de coleta reais, obter modelo/medidas e peso do caminhão, conferir vias em campo e versionar o percurso sem invalidar operação em andamento.
