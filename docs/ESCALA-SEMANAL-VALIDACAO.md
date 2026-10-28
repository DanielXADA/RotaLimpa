# Escala semanal — validação em 03/10/2026

São Brás foi configurada para terça, quinta e sábado. O turno Manhã existente foi preservado; o horário de chegada permanece conforme as rotas anteriores. Não foi definido um horário fixo.

## Firebase e Android

Somente rotas/rota_sao_bras_001 recebeu diasSemana [2,4,6] e horarioVariavel true. Os pontos, motorista, veículo e demais campos foram preservados. O cadastro anterior está em docs/firebase/saobras-antes-escala-2026-10-03.json. Nenhuma regra, perfil ou atribuição por UID foi alterada nesta etapa.

O APK foi instalado no MuMu preservando o login. A lista semanal mostrou somente São Brás, os três dias e o horário variável. A inspeção local confirmou o arquivo de uma operação anterior concluída, com cinco posições e confirmação preservada. Nenhuma nova coleta real foi iniciada para validar a escala.

## Proteção entre dias

Coleta incompleta de outro dia permanece recuperável e pausada; a retomada do GPS é bloqueada até encerrar a operação anterior. Coleta concluída de outro dia pode ser arquivada automaticamente somente após confirmação e sem posições pendentes. Alterações somente de calendário não invalidam uma sessão cuja geometria e atribuição permanecem iguais.

## Testes e limites

104 testes passaram na suíte completa, com análise estática limpa. Um teste adicional da tela semanal passou na execução direcionada, totalizando 105 testes aprovados. O APK foi compilado e instalado. GPS em aparelho físico permanece sem validação.

O modelo já aceita motoristaUid como identidade prioritária, sem fallback para e-mail quando UID está definido. A consulta e as regras de rotas ainda usam e-mail: a migração completa de consultas, regras e cadastros permanece pendente e deverá ocorrer em conjunto.

## Base de percurso indicada pelo usuário

Fonte: chat “Simular rota de coleta em Belém”, identificador 01a1037a-4102-71e2-b47f-73b81cd6e62e.

Foi importada a sequência Pedreira → Marco → Canudos para docs/rotas/belem-pedreira-marco-canudos.geojson. São oito trechos contínuos, total aproximado de 4.101 metros, obtidos do material OSM usado naquele chat. O importador está em tool/importar-referencia-belem.ps1.

Essa geometria é uma referência simulada. A ligação Canudos → São Brás ainda não foi calculada. Restrições de caminhão, sinalização atual, obras e cobertura de todas as ruas não estão validadas. A duração simulada do chat depende de velocidade e quantidade de paradas hipotéticas; não deve ser apresentada como previsão operacional de chegada. A referência não foi incorporada à rota ativa nem enviada ao Firebase.
