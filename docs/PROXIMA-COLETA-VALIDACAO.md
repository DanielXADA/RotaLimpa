# Próxima coleta — 03/10/2026

## Comportamento
Após encerramento confirmado, o mapa oferece “Preparar próxima coleta”.
Há confirmação antes de preparar. Snapshot e pontos da operação encerrada são arquivados localmente por UID e ID da operação, em uma transação SQLite que também libera a sessão atual. Os históricos remotos não são apagados.
A próxima operação começa com progresso zero e sem GPS ativo. Ao iniciar GPS, recebe novo horário de início; o encerramento gera novo ID.
Uma operação ainda pendente ou em andamento não pode ser substituída. A atribuição precisa estar disponível no dia atual.
Ao reabrir uma operação encerrada, o mapa permite preparar a próxima. Depois de um novo encerramento, o relatório oferece retorno ao mapa.
Encerramento parcial pede confirmação e mostra o percentual. Cancelar não encerra nem interrompe a coleta. Reenvios já autorizados de pedidos persistidos não repetem a confirmação.

## Verificação
96 testes Flutter aprovados, análise sem avisos e APK debug gerado.
Novos testes verificam duas operações com IDs distintos, recuperação após fechamento, arquivo dos pontos anteriores, bloqueio de pedido não confirmado e cancelamento/confirmação da coleta parcial.
Regras do Firebase permanecem iguais às publicadas na etapa anterior; não houve novo teste/publicação de regras.

## Limites
Arquivamento durável desta etapa é Android. Em outras plataformas, uma coleta real não é substituída sem armazenamento compatível.
A atribuição ainda usa o calendário e vínculo atuais; datas, turnos e migração para UID são a próxima etapa.
Históricos longos ainda precisam ser divididos para evitar o limite de documento remoto.
O arquivo local pode ser perdido com limpeza de dados ou desinstalação; os históricos confirmados no Firebase permanecem.
MuMu: APK atualizado sem limpeza de dados; São Brás já encerrada recuperada no mapa, botão e diálogo de próxima coleta conferidos. Diálogo dispensado sem preparar operação real. Confirmação de operações novas validada nos testes isolados.