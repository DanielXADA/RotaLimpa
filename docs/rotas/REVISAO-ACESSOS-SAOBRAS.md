# Revisão de acessos de São Brás — 04/10/2026

A proposta OSRM foi analisada usando apenas os dados já disponíveis neste computador. Não houve nova consulta externa ou alteração da rota ativa.

Dos 229 segmentos da geometria, 227 correspondem geometricamente a vias da cópia OSM; 2 permanecem sem correspondência. Não foi identificado conflito de sentido nos segmentos correspondidos. Essa conferência não valida todas as conversões da proposta, nem acesso de caminhão.

Foram selecionados 46 registros de via correspondentes ao trajeto. 13 precisam de revisão por serem alamedas, passagens, vilas, serviços ou acessos restritos. 5 registros contêm access=private. Isso exige confirmar a possibilidade de acesso para coleta; não significa automaticamente que a coleta seja proibida, pois podem existir permissões ou exceções operacionais não verificadas.

## Vias prioritárias para revisão

| Via | ID OSM | Classe | Acesso cadastrado |
| --- | --- | --- | --- |
| Via sem nome | 1365139726 | service | Não informado |
| Alameda 131 | 265734077 | residential | Não informado |
| Via sem nome | 839494735 | service | private |
| Via sem nome | 992802650 | service | private |
| Via sem nome | 839494733 | service | private |
| Via sem nome | 992533863 | service | Não informado |
| Passagem Monte Cristo | 265734072 | residential | Não informado |
| Passagem Santo Antônio | 344887378 | residential | Não informado |
| Alameda 151 | 265734075 | residential | Não informado |
| Passagem Marcílio Dias | 40583341 | residential | Não informado |
| Via sem nome | 265734076 | service | private |
| Via sem nome | 839494734 | service | private |
| Vila Cardoso de Brito | 431588474 | living_street | Não informado |

## Opções locais para pontos 7 e 11

| Ponto | Via do OSRM | Ajuste OSRM | Outra via próxima a conferir | Distância do ponto original |
| --- | --- | --- | --- | --- |
| 7 | Vila Cardoso de Brito | 40.5 m | Avenida Conselheiro Furtado | 55.8 m |
| 11 | Via sem nome | 30.2 m | Avenida José Bonifácio | 33 m |

As opções acima são projeções geométricas em vias que não possuem as restrições explícitas filtradas na cópia OSM. Não comprovam acesso público, adequação para caminhão ou atendimento ao endereço correto. Não devem substituir um ponto real sem conferir a necessidade de coleta. Nenhum ponto foi deslocado no cadastro.

## Próximas decisões

1. Confirmar se os 13 pontos representam coleta real ou desenho de teste. Essa pergunta foi apresentada ao usuário e permanece pendente.
2. Confirmar se os acessos privados precisam ser atendidos e se existe permissão para o caminhão.
3. Conferir pontos 7 e 11 e os dois segmentos sem correspondência local.
4. Obter modelo ou medidas e peso do caminhão e revisar manobras e sinalização.
5. Preparar nova versão de percurso somente depois de definir pontos e vias corretos, preservando a operação em andamento.

Os arquivos saobras-revisao-acessos.json e saobras-opcoes-pontos-7-11.json registram o diagnóstico completo. Ferramentas: tool/revisar-acessos-saobras.mjs e tool/preparar-revisao-acessos.mjs.
