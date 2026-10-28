# Recuperação da sessão de coleta — 03/10/2026

## Comportamento

No Android, a operação real salva em SQLite a geometria detalhada da rota, trechos validados, progresso, distância, horário inicial, posição e histórico GPS. Snapshot e novos pontos são gravados juntos em uma transação; pontos antigos não são regravados. O início é salvo mesmo antes de chegar um ponto GPS.

Ao reabrir a mesma rota na mesma conta, a sessão é recuperada antes de consultar GPS ou recalcular ruas. Ela abre pausada e apresenta um aviso para retomar. O primeiro ponto após retomada não soma deslocamento que ocorreu enquanto o aplicativo estava encerrado. O horário inicial é mantido; o tempo continua sendo tempo decorrido desde o início, incluindo pausas, conforme a regra anterior do app.

UID e rota separam os registros locais. A atribuição atual precisa coincidir com a versão salva. Se veículo, motorista, calendário ou pontos da atribuição mudarem, a retomada é bloqueada e os dados ficam preservados para revisão. Testes e simulações não sobrescrevem operações reais. Uma coleta real iniciada precisa ser finalizada antes de iniciar simulação.

## Validação automatizada

84 testes Flutter passaram; análise estática limpa. Oito cenários novos verificam início sem GPS, falha de armazenamento, reabertura SQLite e cubit, histórico após retomada, isolamento de contas/rotas, mudança de atribuição, simulações e rollback de gravação inconsistente.

## Limites

A sessão é salva a cada atualização GPS e nas mudanças de início/pausa/encerramento. Uma interrupção antes da confirmação local da transação pode deixar o último evento ainda não gravado. A fila de envio de posições e a sessão usam bancos separados; não constituem uma transação única entre si.

O banco não recupera dados apagados por desinstalação ou limpeza de armazenamento. Este recurso está integrado ao Android; falta validação física. A continuidade do GPS após o sistema encerrar o processo não é garantida: a retomada exige abrir o app e acionar GPS.

A etapa seguinte implementou pedido durável e transação idempotente, documentados em FINALIZACAO-VALIDACAO.md. Abertura de uma nova operação para a mesma atribuição concluída também depende desse fluxo; não reiniciamos automaticamente uma coleta encerrada.

## Arquivos e ambiente

Armazenamento: lib/features/tracking/data/repositories/sqlite_tracking_session_store.dart. Integração: TrackingCubit e RouteMapScreen. Testes: test/tracking_session_test.dart. Validação Android isolada: tool/session_device_validation.dart e tool/session_validation_fixture.dart, sem Firebase ou GPS real.

Projeto, ferramentas, caches, banco do emulador e compilação permanecem no D:. Backup anterior de TrackingCubit: D:/Desenvolvimento/backups/sessao-2026-10-03.
## Prova no MuMu
- SESSION_DEVICE_SAVED:points=2,paused=true
- Processo encerrado pelo Android e app reaberto.
- SESSION_DEVICE_RECOVERED:points=2,paused=true,start=preserved,progress=preserved
- SESSION_DEVICE_CONFIRMED:points=3,history=preserved

Teste com banco SQLite exclusivo e repositório/GPS fictícios, sem inicializar Firebase. Nenhuma rota, perfil ou regra de produção foi alterada. Captura: D:/Desenvolvimento/temporarios/session-validation.png.


Verificação final: versão normal reconstruída e instalada no MuMu. Login São Brás preservado; mapa abriu normalmente, GPS pausado, finalização desabilitada antes do início. Consulta autenticada retornou 1 rota (São Brás), somente da conta conectada. Conexão temporária de diagnóstico removida.

