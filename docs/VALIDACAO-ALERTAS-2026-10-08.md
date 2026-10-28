# Validação dos alertas — 08/10/2026

Resultado: 30 testes automatizados aprovados em collection_journey_test, collection_journey_integration_test, collection_approach_test, citizen_map_test, citizen_collection_card_test e map_test_course_test.

Cobertura: início, aproximação, iminência e passagem em ordem; deduplicação; rua paralela; GPS antigo ou impreciso; caminhão parado ou reverso; ruído no ponto; sessão/revisão alterada; percurso ambíguo; mapa e painel.

Inspeção Android: os três textos de notificação estão implementados no canal br.com.rotalimpa/notificacoes. MuMu 127.0.0.1:16416 conectado, Rota Limpa em primeiro plano, permissões POST_NOTIFICATIONS e ACCESS_FINE_LOCATION concedidas. Localização reportada próxima de -1.453209,-48.460396 com precisão positiva de aproximadamente 0,02 m; este valor é simulado pelo emulador, não uma precisão física demonstrada. O bloqueio anterior de precisão zero não está presente na leitura atual.

Limite: esta validação não demonstra a entrega visual das três notificações Android durante uma sessão LINHA-01 no Firebase. Falta conectar o código dessa sessão no aplicativo e executar o simulador. Nenhuma escala foi ativada, nenhum percurso foi liberado e nenhum resultado ponta a ponta foi presumido. Notificações com aplicativo fechado permanecem fora desta etapa.

## Investigação após relato de ausência de avisos

Consulta somente leitura às sessões do participante confirmou:
- 1HPaLxgb1mW9ZO4obNP6: percurso da LINHA-01, ponto de referência do MuMu a aproximadamente 207,7 m da geometria.
- 5h0RhZohaMuV0hDskqaV: outro percurso recente, ponto de referência a aproximadamente 26,2 m da geometria; projeção ao longo em 1233,3 m, última distância transmitida 1290 m e status pausado.

A faixa aceita é 20 m, incluindo a precisão. Portanto ambas as geometrias recusam esse ponto e nenhum evento de alerta deve ser gerado nessa condição. Permissões Android continuam habilitadas e APK instalado em 08/10/2026 17:33:07, posterior ao código do fluxo de avisos. Código conectado e mensagem exibida no aplicativo foram solicitados para confirmar qual sessão foi usada. Não se ampliou o corredor para evitar falsos avisos em rua próxima. Ajustar o percurso para o ponto de coleta escolhido e reiniciar uma sessão antes de nova verificação ponta a ponta.

## Causa identificada e correção do ensaio

O participante salvou um ponto de coleta diferente do GPS do MuMu. Esse ponto fica a 2,58 m do percurso da sessão 5h0RhZohaMuV0hDskqaV, projeção sem ambiguidade em 1231,3 m. O simulador cidadão ainda utilizava exclusivamente GPS: omissão de integração do ponto fixo, não falha demonstrada do canal Android.

Correção: conexão lê o perfil do próprio usuário no servidor e usa o ponto salvo exclusivamente no ensaio, com margem conservadora manual de 15 m. Se não houver ponto, mantém GPS. Mapa mostra a mesma referência usada nos avisos; ponto sem associação segura mostra motivo e distância. Associação operacional continua pendente e os limites de rua permanecem preservados. Testes de regressão comprovam ponto salvo na rua com telefone fora dela e rejeição do ponto salvo fora da rua. 19 testes aprovados, análise dos dois arquivos sem problemas.

Validação adicional: ensaio integrado das quatro etapas executado com ponto salvo e margem manual de 15 m; seis testes direcionados aprovados. APK final compilado e instalado com adb install -r no MuMu, atualização confirmada em 08/10/2026 20:31:23. Dados locais preservados. Repetição visual pelo usuário ainda necessária: conectar código, reiniciar simulação e iniciar desde o começo.

Correção de distribuição: APK anterior omitira PROXIMITY_TEST_ENABLED. Regerado com --dart-define=PROXIMITY_TEST_ENABLED=true e reinstalado no MuMu. scripts/build_citizen_test.ps1 preserva a configuração nas próximas gerações.

## Captura da sessão GAF0alNvR9dyoDcLdfzl

Captura mostra app conectado ao mesmo código da plataforma, ponto salvo reconhecido, contador zero e indisponibilidade; plataforma exibia simulação em 210 m. Leitura posterior no Firebase confirmou status pausado em 210 m. Reprodução da geometria exata em teste automatizado confirma que associação e progressão conseguem produzir aproximação, iminência e passagem.

Duas correções de fluxo: (1) app retém a amostra ligeiramente futura e a reavalia pelo relógio antes de aceitá-la, sem liberar horários futuros ou posições vencidas; antes a rejeição inicial perdia a amostra e não tentava novamente. Essa condição foi encontrada no código, mas não capturada em registro dessa sessão. (2) simulador web ignora perda de foco enquanto visível (inactive), mantendo pausa em hidden/paused/detached; antes qualquer saída de resumed pausava ao alternar para MuMu. Mensagens de indisponibilidade agora distinguem relógio futuro, pausa e falta de atualizações. Análise de dois arquivos sem problemas e 13 testes direcionados aprovados.

Validação visual das notificações segue pendente de nova execução com ambas as versões atualizadas. Não foi declarado sucesso ponta a ponta.
