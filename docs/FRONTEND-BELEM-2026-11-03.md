# Referência Rota Limpa Belém — integração administrativa

## Material analisado

Arquivo: `rota-limpa-belem-codigo.zip`, fornecido pelo responsável pelo projeto. Extração de referência em `build/belem-reference-20261103/`, fora do Git. O pacote contém 13 telas React/TypeScript, cinco modais, mapa SVG, componentes, estilos, tipos e dados demonstrativos. Seus scripts e dependências não foram executados.

É um protótipo de interface: o `App.tsx` mantém dados em memória, move caminhões aleatoriamente, varia sensores fictícios e altera estados locais. O mapa SVG usa posições ilustrativas. A aplicação Flutter e os contratos reais do Firebase foram preservados.

## Aproveitamento aplicado

### Agenda, turnos e terminal

- Agenda semanal calculada a partir de `diasSemana` ou `dataColeta` já cadastrados nas escalas.
- Navegação entre semanas, indicação de hoje, seleção de dia e retorno a todas as datas. Virada do ano identificada no cabeçalho.
- Semana iniciada na segunda-feira; data de hoje calculada em Belém (UTC-3), independente do fuso do computador.
- Os contadores usam os filtros de busca, situação, terminal e atribuição. São previsões de cadastros, não confirmações de coleta.
- Calendários ausentes ou inválidos não se tornam coleta diária: continuam acessíveis em Todas as datas. Arquivados ficam excluídos.
- Modo Lista ou Por turno, com colunas de manhã, tarde e noite no desktop e disposição vertical em telas menores. Registros com turno desconhecido têm grupo separado.
- Filtro explícito por terminal e ação Limpar filtros. Percursos de uma escala e ações protegidas continuam nos cartões originais.
- Atalho do planejamento da frota para consultar a grade por turno. Essa navegação não atribui motorista, não reivindica escala e não exige um novo cadastro de veículo.
- Explicação de ativação passou a mencionar a antecedência configurada, evitando afirmar sempre uma hora quando a configuração tiver sido alterada. Não foram importados os horários fixos divergentes do protótipo.

### Navegação e acabamento

- Busca rápida de áreas no cabeçalho desktop e na barra compacta: filtro por nome, seleção por clique e Enter para abrir o primeiro resultado.
- Busca de telas, escalas, percursos, motoristas, caminhões e Lixeira tolera diferenças de acentuação e caixa.
- Indicadores com duas ou três métricas ocupam toda a largura, sem reservar uma quarta coluna vazia.
- Agenda com botões identificados, seleção semântica, quebras responsivas, fonte ampliada e contraste em tema escuro.
- Cabeçalho desktop apresenta data/hora operacional de Belém.

### Editor de percurso

- Resumo da geometria existente: pontos, extensão do traçado e estado de desenho/conferência/salvamento.
- Distância calculada entre coordenadas existentes, sem constantes fictícias por rua e sem estimativa inventada de tempo ou produtividade.
- Lista expansível de ruas sugeridas, com nomes distintos e indicação de que ainda precisam ser conferidos.
- Orientação visual da sequência desenhar, conferir acesso e sentido, salvar, revisar alertas e liberar. Salvar ou conferir no editor não equivale a liberar operação.
- Ajuste incremental às ruas, OSRM, bloqueios de acesso, simulação controlada e imutabilidade de versões salvas continuam com seus fluxos existentes.

### Atendimento e administração

- Central de alertas com contagem das conferências e das prioridades, filtro de prioridade e atalho para respostas dos moradores.
- Não são contadores de notificações entregues ou lidas. O ciclo de quatro avisos e o diagnóstico real foram mantidos.
- Programação por ponto com busca por linha/código e filtro de vínculos que precisam de atenção. Busca limitada à página e contexto dos indicadores claramente informados.
- Lixeira exibe quantidade dos registros que correspondem à categoria e busca. Restauração, senha recente, confirmação nominal, verificação de dependências e expurgo retomável foram preservados.
- Credenciais e impressão de crachá continuam na área protegida; não foram colocadas senhas ou QR Codes nas tabelas gerais.

## Relação com as telas do pacote

| Tela da referência | Destino e limites |
| --- | --- |
| Dashboard | Cabeçalho, busca rápida, indicadores e detalhes; mantém o mapa geográfico e telemetria reais da revisão anterior. |
| ShiftCalendar | Agenda semanal, filtro por terminal e visualização por turno com dados existentes. |
| FleetPlanning | Grade por turno ligada ao planejamento; garagem, manutenção e boxes ilustrativos não ativados. |
| RouteEditor | Resumo real de geometria, etapas de revisão e lista de nomes sugeridos; sem inventar quilômetros por ponto. |
| Terminals | Mantidos os cartões, linhas e busca existentes; sem população atendida ou bases municipais inventadas. |
| Drivers | Refinamento da busca; mantidos detalhe, credenciais e impressão reais. Sem score, certificados ou envio de WhatsApp fictícios. |
| TrucksDevices | Refinamento da busca e vínculo de aparelho fixo existente. Sem CAN-Bus, bateria, Knox, kiosk ou substituição remota simulada. |
| CitizenAlerts | Resumo de pendências, prioridade, fluxo de quatro etapas e diagnóstico. Sem marégrafo, suspensão automática ou disparos multicanal inexistentes. |
| PublicSchedule | Busca e atenção na consulta real por ponto; calendário segue as linhas aprovadas, não o bairro isolado. Sem ETA ou histórico ilustrativo. |
| TrashBin | Quantidade, busca e apresentação da Lixeira real. Sem prazo de 30 dias ou auditoria criptográfica fictícia. |
| AdminSettings | Preferências, turnos configuráveis e estado das integrações existentes; sem MQTT, chaves de API ou sessões remotas inventadas. |
| NightShift | Aproveitada a organização por turnos na agenda; não importados cadastros de hospitais, MTR ou afirmações de conformidade sanitária. |
| Isothermic | Não ativada: sensores, cadeia de frio e comandos de incineração dependem de equipamento e fluxo específicos. |

O mapa vetorial foi mantido apenas como referência visual. Não substitui Google Maps/OSM, coordenadas, acesso do caminhão, sentido de circulação ou cálculo de percurso reais.

## Verificação e entrega

Evidências em `build/belem-*`: testes focais e completos, análise estática, capturas de componentes com dados fictícios, compilação e publicação. Administração **1.2.13/17**. Esta etapa não gera APK, não altera regras nem publica alterações na main. Nenhuma coleta ou notificação em produção foi acionada para testar o frontend.

Resultado local: **454/454 testes Flutter aprovados**, com cenários de calendário recorrente, data única, calendário inválido, mudança de semana/ano, UTC-3, filtro por data sem alterar rascunhos, busca e navegação, fonte ampliada, tema escuro, resumo geométrico e filtros de programação. Análise estática final sem problemas. Evidências: `build/belem-flutter-all.log`, `build/belem-analyze-final.log` e `build/belem-final-targeted.log`.

Prévias: **11/11 testes visuais e de navegação aprovados**; telas de painel, escalas, motoristas e percursos conferidas em `build/belem-preview/`, com cadastros fictícios e mapa substituído no teste. Esses testes não representam operação em produção.

Compilação web concluída e Hosting publicado em **03/11/2026, 23h51 (Fortaleza)**. Versão, código e JavaScript principal conferidos online: SHA256 `4281892620a76e7dd14b86bccea2afca01e1f57f5c1d3b1e89d85d9a3a0af84a`. Recibo em `build/belem-hosting-verification.json`. As alterações permanecem na área de trabalho, sem commit ou push.
