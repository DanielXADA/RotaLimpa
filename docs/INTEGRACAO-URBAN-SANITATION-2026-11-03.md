# Integração da referência Urban Sanitation Operations — 03/11/2026

## Avaliação do material

O arquivo `urban-sanitation-operations.zip` contém um protótipo React/Vite com 13 telas, componentes, dados demonstrativos e um guia visual. A extração de referência está em `build/urban-reference-20261103/`, fora do versionamento. As instruções de execução do arquivo são documentação de terceiros; nenhum script, instalador ou dependência do ZIP foi executado.

O protótipo usa estado local e posições alteradas aleatoriamente a cada 2,4 segundos. Despachos, chamados, inspeções e abastecimentos não são persistidos em servidor. Vários textos de sucesso apenas refletem alterações em memória. A integração mantém a aplicação Flutter e os contratos existentes do Firebase, sem importar essa simulação para a operação real.

## Aproveitamento por área

| Referência | Aplicação no Rota Limpa |
| --- | --- |
| Dashboard / MetricCard / StatusBadge | Mantidos os componentes compartilhados, identidade azul/verde, indicadores derivados dos cadastros e situação real do GPS. Acrescentados filtros operacionais e quantidade de execuções visíveis. |
| GIS / filtros / veículo selecionado | Busca por caminhão, placa ou percurso; filtros de posição recente, posição indisponível, desvios e pausas. A mesma seleção filtra lista e marcadores. Seleção de caminhão destaca o registro e permite centralizar sua posição válida. |
| GIS / ampliar / enquadrar | Mapa ampliado com atualização por Firestore e temporizador de validade. Enquadramento dos caminhões filtrados. Posições antigas permanecem consultáveis na lista, sem marcador. |
| GIS / replay | Revisão de recibos já encerrados: avanço entre amostras GPS e horários registrados, centralização opcional e linhas entre amostras. Dados inválidos produzem lacunas; não são interpolados. Até 5.000 amostras são apresentadas, com limite informado. |
| AnalyticsReports | Nova área **Relatórios operacionais**, com recibos de encerramento, percurso, veículo, início, fim, duração e quantidade de amostras GPS. Sem estimativas inventadas de tonelagem, produtividade ou cobertura. |
| CitizenTickets | A mecânica de consulta, filtro e detalhe foi aplicada a **Respostas dos moradores**, usando os retornos já registrados pelo app: coletado, perdeu e próxima coleta. Não foi criado um canal 156 fictício ou um segundo cadastro de moradores. |
| Exportação | CSV da página e filtros exibidos, acentuação preservada, separador `;`, aspas escapadas e neutralização de fórmulas. Download local, sem envio de dados para serviço externo. Exportação de respostas omite identidade e coordenadas do morador. |
| DispatchQueue / NewDispatch | Aproveitados busca, situação, resumo e organização visual no fluxo existente de escalas. Mantidas reivindicação, reserva e regras de execução; não há botão que simule iniciar/encerrar caminhão pelo painel. |
| Sectors | Reutilizados terminais, linhas, percursos e planejamento da frota já existentes. Nenhum segundo catálogo de setores foi criado. |
| FleetRegistry / Crews | Mantidos os cadastros com busca, detalhes, atribuições e vínculo de aparelho fixo. Credenciais continuam na área protegida. |
| Settings / Header / Sidebar | Navegação por grupos, recolhimento, estado de conexão e atalhos existentes preservados. Relatórios em Operação; respostas em Atendimento. Nenhuma configuração de hardware fictícia adicionada. |
| Ecopoints | Sensores, nível de enchimento, bateria e temperatura dependem de integração inexistente. Módulo não ativado. |
| LandfillScale | Pesagem, tara, peso líquido, balança e aterro exigem fluxo auditável e fonte própria. Não foram convertidos em indicadores reais. |
| FuelDepot | Abastecimento e custo por quilômetro dependem de hodômetro e lançamentos verificados. Sem dados inventados no painel. |
| Checklists | Conceito reservado para inspeção pré-operacional futura, com responsáveis, resultado persistido e tratamento de reprovação. O protótipo presume todos os itens aprovados; essa liberação automática não foi importada. |
| Emergency / rádio / comandos | Não integrados: confirmação visual não comprova comunicação com motorista, emergência ou mudança de percurso. |

## Consultas e limites

- Consultas exclusivamente de leitura nas coleções já autorizadas à administração: `historico_rotas` e `feedback_coletas`. Nenhuma regra ou permissão ampliada.
- Intervalo padrão de sete dias, ajustável para até 93 dias. Consultas por data de registro no servidor, em ordem decrescente, com limite de 31 documentos para exibir 30 e detectar a próxima página. Cursores de documentos preservam desempate de datas iguais.
- Consultas exigem resposta do servidor. Erros e carregamento não reaproveitam números de uma página anterior. Não há consulta contínua ao histórico.
- Busca, indicadores e CSV se referem à página atual, explicitamente identificada. Uma página filtrada vazia não implica ausência de resultados nas demais páginas.
- Datas e períodos são apresentados em Belém (UTC-3). Strings ISO antigas sem fuso são interpretadas como horário operacional de Belém; registros com offset ou `Timestamp` mantêm seu instante.
- Encerramento não comprova coleta em todos os imóveis. Amostra GPS não representa peso ou número de imóveis coletados. Respostas dos moradores são declarações, sem cálculo de taxa de coleta presumida a partir da ausência de resposta.
- Revisão do trajeto é histórica e somente leitura; não transmite posições nem aciona alertas.
- O mapa ampliado consulta todos os caminhões; os filtros do painel ficam no painel. Posições simuladas, concluídas, inválidas, futuras ou antigas não entram como posições reais válidas.

## Correções associadas

1. Remover veículos simulados também do cálculo de posições e pendências reais, além da lista.
2. Evitar pendência falsa de caminhão indisponível para escala por reivindicação ainda sem vínculo de veículo.
3. Remover o limite visual silencioso de oito execuções: lista completa com rolagem própria e total informado.
4. Identificar coordenadas inválidas como posição indisponível, mesmo quando o horário do registro é recente.
5. Reiniciar a consulta se o componente de relatórios mudar de tipo, evitando reaproveitar registros de encerramentos na tela de respostas.

## Verificação e entrega

As evidências ficam em `build/urban-*`: análise estática, suíte Flutter, testes de exportação, prévias visuais com registros fictícios, compilação web e recibo de publicação. As prévias não representam coletas de produção.

Suíte completa executada: **442/442**. Após a correção de troca de relatório e os cenários adicionais do mapa, bateria focal final: **25/25**. Exportação e impressão no navegador: **7/7**. Prévia visual e responsividade dos relatórios: **8/8**, com capturas de componentes reais e dados fictícios. Regras existentes consultadas no código; não foi necessária alteração de regras ou novo módulo de escrita.

Administração: versão **1.2.12/16**. APKs mantidos nas versões anteriores. Nenhuma exclusão, simulação operacional em produção, publicação de regras, commit ou push faz parte desta entrega. Inspeção de caminhões, pesagem, combustível e sensores devem ser avaliados como etapas próprias antes de ampliar o banco e as permissões.

Análise estática final sem problemas e compilação web concluída. Publicação em **03/11/2026, 22h53 (Fortaleza)**, conferida por versão, conteúdo do HTML, arquivo de exportação e SHA256 do JavaScript principal recebido do Hosting: `8220509b9a75772ed356c2e520efb50704e3feac7a79f19b2579a378b9b7352d`. Recibo: `build/urban-hosting-verification.json`. Essa verificação confirma a entrega dos arquivos; não representa uma nova coleta física nem uma simulação de alertas em produção.

## Próximas expansões recomendadas

1. Inspeção pré-operacional: responsável identificado, itens sem aprovação presumida, persistência e bloqueio/revisão de reprovações. É o módulo novo do ZIP mais próximo da operação atual.
2. Tratamento de ocorrências: protocolo persistido e acompanhamento, aproveitando o retorno do morador sem duplicar dados pessoais ou afirmar integração com um canal municipal.
3. Consolidação de relatórios de períodos completos: exportação em lotes e agregações controladas, distinguindo resumo global dos indicadores da página atual.
4. Abastecimento, pesagem e manutenção somente após definir a origem dos registros, a responsabilidade pelo lançamento e a trilha de alterações.
