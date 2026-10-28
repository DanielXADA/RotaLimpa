# Gerar percurso por bairros — primeira versão

Na administração, abra Percursos → Gerar percurso por bairros.

1. Informe de um a três bairros de Belém, separados por vírgula.
2. Marque a consulta pública dos limites e das ruas no OpenStreetMap/Overpass.
3. Carregue as ruas e confira os limites em azul e as vias pendentes.
4. Marque o início em uma rua carregada. O fim é opcional: sem ele, retorna ao início.
5. Gere a proposta. Laranja indica coleta; roxo, deslocamento; vermelho, trecho ainda não coberto.
6. Abra cada etapa no editor, confira o desenho e salve. A revisão de alertas importa também a distinção entre coleta e deslocamento.

## Algoritmo e cobertura

A malha usa nós e segmentos conectados do OpenStreetMap. Sentidos únicos, incluindo `oneway=-1`, são respeitados. A próxima passagem ainda não atendida é escolhida pelo custo da conexão mais sua extensão. Deslocamentos usam caminhos mínimos na malha dirigida carregada. A primeira passagem pelo segmento exigido é coleta; passagens repetidas são deslocamento.

É uma heurística por distância, não um solver de ótimo global nem de tempo real de coleta. Não usa trânsito, capacidade, descarga, duração do atendimento, dimensões do veículo ou restrições de conversão. Não confirma atendimento dos dois lados. A identificação de bairro depende de um limite fechado e sem ambiguidade: o sistema não inventa limites ausentes ou abertos.

Um segmento é candidato à coleta quando seu ponto médio está dentro do polígono do bairro e do município. Pequenos trechos na divisa precisam de conferência. Vias de acesso proibido/privado e condições de acesso variáveis ficam como pendências. Autoestradas e vias expressas entram apenas como conexões. A cobertura é da malha elegível consultada, não uma garantia de que todas as ruas reais estejam mapeadas.

As conexões incluem um contexto de aproximadamente 550 m ao redor dos limites. Conexões que exigem sair desse contexto podem ficar sem solução. Trechos desconectados ou fim inalcançável impedem a transferência ao editor; não são substituídos por retas.

Consultas incompletas do Overpass e malhas acima de 3.000 trechos exigidos/30.000 conexões são recusadas. Propostas completas são divididas em etapas de até 350 pontos, 9 km e 60 grupos de trechos, sem truncar o traçado. Cada etapa fica como teste, sem liberação operacional e sem catálogo conferido.

## Validação

Testes cobrem sentidos únicos, retorno em ruas sem saída, proibição de atalhos entre componentes, acessos restritos, montagem dos polígonos, consultas incompletas e continuidade das etapas. Dados públicos reais confirmaram a existência dos limites dos três bairros do exemplo. A montagem encontrou uma abertura no limite de Terra Firme e recusou calcular sua cobertura, conforme previsto.

Não foram alteradas regras Firebase, escalas, contas, linhas nem aplicativos instalados. A gravação de uma nova etapa segue pelo editor já existente.

Fontes: https://dev.overpass-api.de/overpass-doc/en/full_data/area.html e https://wiki.openstreetmap.org/wiki/Key:oneway .

Validação pontual com dados públicos consultados nesta etapa:
- Cremação: 688 trechos elegíveis, todos cobertos; retorno ao início alcançado; 52,8 km de proposta; oito grupos de vias restritas pendentes.
- Terra Firme: limite aberto, com duas extremidades sem fechamento; geração recusada.
- Curió-Utinga: 2.212 trechos elegíveis, 638 sem cobertura nessa malha/contexto e fim não alcançado; transferência ao editor bloqueada; 55 grupos de vias restritas pendentes.

Os números acima descrevem essa consulta e o início usado na validação. Não são um plano oficial, uma homologação de ruas ou uma medida de ótimo. O teste com dados reais foi pontual; os 20 testes de regressão mantidos no projeto usam dados controlados, sem depender da disponibilidade do serviço público.

## Prioridade de ruas, travessas e avenidas

A opção vem ativada no gerador. Passagens (incluindo abreviações Pass., Psg. e Pge.), becos, vielas e vias marcadas como `highway=service` deixam de ser alvos da coleta nessa proposta. Permanecem como conexões trafegáveis quando permitidas pelo mapa; não são marcadas como coleta mesmo se o percurso passar por elas.

A lista de vias fora da coleta fica visível. Desativar a opção recupera a cobertura da malha original sem uma nova consulta, e invalida a proposta anterior. A cobertura apresentada sempre considera o modo selecionado, não todo o bairro.

Ruas sem saída nomeadas como ruas, travessas ou avenidas continuam exigidas: excluí-las deixaria moradores sem atendimento. Pontas com apenas um vizinho na malha consultada são listadas como possíveis trechos sem saída para conferência; isso pode também decorrer de mapa incompleto ou do limite da consulta. Nomes não provam largura nem capacidade de manobra do caminhão.
