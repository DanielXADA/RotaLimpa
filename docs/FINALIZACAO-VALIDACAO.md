# Finalização protegida — 03/10/2026

## Resultado

A coleta real interrompe GPS e salva um pedido de encerramento no SQLite antes de aguardar a rede. O identificador aleatório de 128 bits, horário final, duração, progresso e histórico do pedido permanecem fixos nas novas tentativas. Enquanto ele aguarda confirmação, GPS e simulação ficam bloqueados. A tela informa a pendência e oferece reenvio. Tentativas automáticas acontecem a cada 15 segundos com a tela de rota ativa; erros aparecem sem alertas repetidos nessas tentativas.

Após confirmar posições pendentes e gravações anteriores do SDK, o repositório executa uma transação: cria histórico pessoal, cria recibo/histórico operacional com ID determinístico por UID e pedido, e remove o veículo ativo compatível. Tudo é confirmado junto. Um veículo de outra rota ou atualizado após o fim do pedido não é removido.

Na repetição, o recibo operacional existente e seu conteúdo são conferidos. Não se cria outro histórico nem se reescreve o horário de criação. Se o titular já apagou seu histórico pessoal, o recibo existente não o recria. Só o servidor confirmado leva a sessão a concluída. Falha ao guardar essa confirmação no aparelho conserva o pedido para revalidar o mesmo recibo na próxima abertura.

Simulações continuam sem histórico real. O status pessoal diferencia conclusão total e parcial conforme o progresso. Não houve alteração de calendário ou encerramento artificial da rota de São Brás em produção.

## Validação

- Análise Flutter limpa; 92 testes Flutter passaram.
- Sete testes novos de recuperação: rede indisponível, resposta perdida após commit, posições pendentes, falha em guardar pedido, falha em guardar confirmação local toques concorrentes e limpeza do aviso após sucesso.
- Teste de interface confirma aviso de pendência, reenvio e bloqueio de GPS/simulação.
- 32 testes das regras passaram; atomicidade e leitura de documentos ausentes foram testadas sem liberar históricos pessoais de outra conta.
- MuMu com aplicativo Firebase secundário, usuário fictício, projeto demo, Auth/Firestore locais e dois arquivos SQLite exclusivos.
- Primeira execução sem rede: FINALIZATION_DEVICE_SAVED:pending=2,request=durable.
- Processo encerrado e reaberto; servidor confirmou: FINALIZATION_DEVICE_REMOTE_CONFIRMED:global=1,local=pending. Pedido local deliberadamente mantido pendente para simular confirmação perdida.
- Segundo encerramento do processo e reabertura: FINALIZATION_DEVICE_CONFIRMED:global=1,personal=1,active=0,pending=0. Mesma operação, sem duplicação.

## Regras e implantação

Regras publicadas em 03/10/2026 às 17:09 (UTC-3). Somente duas verificações de ausência foram acrescentadas: motorista pode consultar um ID inexistente em histórico operacional ou veículos ativos. Documentos existentes continuam exigindo titularidade. Históricos operacionais permanecem imutáveis para motoristas; histórico pessoal continua restrito ao próprio UID.

O texto publicado foi conferido por SHA-256 contra firestore.rules. Backup anterior em D:/Desenvolvimento/backups/finalizacao-2026-10-03/firestore.rules. Nenhum perfil, rota ou documento de produção foi criado ou migrado para os testes.

## Limites e próximos itens

A garantia local de recuperação está integrada ao Android. Desinstalar ou limpar dados apaga pedidos ainda não enviados. Após revogar uma atribuição/perfil, o servidor pode negar encerramento; dados permanecem salvos para revisão administrativa. Datas da atribuição ainda são validadas pelo aplicativo.

O histórico operacional ainda contém a lista de pontos num documento. Históricos que excedam limites do Firestore precisam de armazenamento em blocos; rejeição mantém o pedido pendente, sem perda local. A garantia de ausência de duplicação vale para o novo fluxo com ID persistido; históricos antigos criados com IDs distintos não foram consolidados.

Nova operação para a mesma atribuição concluída e confirmação explícita antes de encerrar coleta parcial permanecem no checklist. Falta validar em aparelho físico e uma jornada longa com volume real de GPS.

## Ambiente

Projeto, ferramentas e caches permanecem no D:. Firebase local e conexões Android de teste foram encerrados/removidos após a validação. Código do teste: tool/finalization_device_validation.dart. Captura: D:/Desenvolvimento/temporarios/finalization-validation.png. A versão normal usa lib/main.dart e o Firebase de produção; ela é reinstalada após a validação preservando o login principal.
Validação final: APK normal definitivo instalado no MuMu. Login São Brás preservado, mapa carregado e GPS pausado; nenhuma coleta de produção foi encerrada pelo teste. Consulta autenticada retornou 1 rota, São Brás, pertencente à conta. Diagnóstico somente de leitura; conexão temporária removida.


Conferência visual final: resumo de coleta recuperada mantém todos os controles do mapa visíveis após ajustar sua posição. Versão definitiva reinstalada; login São Brás e sessão recuperada pausada preservados. Análise limpa e testes dos controles/simulações aprovados após o ajuste visual.

