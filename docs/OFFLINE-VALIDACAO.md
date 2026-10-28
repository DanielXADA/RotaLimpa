# Validação offline — 03/10/2026

A fila de posições do Android agora usa SQLite, separada por UID. Cada posição é salva localmente antes do envio; lotes de até 10 registros usam IDs estáveis e só são removidos após confirmação do Firestore. Uma interrupção ou troca de conta conserva registros não confirmados. A tela mostra pendências, envio e erros de permissão. A sincronização é tentada também com GPS pausado, a cada 15 segundos enquanto a tela de rota está ativa.

## Evidências

- Análise Flutter limpa; 76 testes Flutter passaram, incluindo 9 cenários de persistência/reenvio e testes de interface e finalização bloqueada por pendências.
- 29 testes de segurança passaram: acesso entre contas, alteração de perfil, lotes, reenvio idêntico e UID forjado.
- MuMu Android: aplicativo Firebase secundário, conta fictícia, projeto demo-rotalimpa-security, Auth/Firestore locais e arquivo SQLite exclusivo de teste. Nenhuma posição de teste foi enviada à produção.
- Primeira execução: OFFLINE_DEVICE_SEEDED:2 com rede Firestore desabilitada.
- Processo encerrado e aplicativo reaberto: OFFLINE_DEVICE_RECOVERED:2.
- Confirmação: OFFLINE_DEVICE_CONFIRMED:remote=2,pending=0. Dois registros únicos no servidor local; nenhum pendente.
- Regras de propriedade dos pings publicadas no Firebase de produção às 16:15 (UTC-3), com texto idêntico ao arquivo testado. Rotas e perfis não foram migrados.

## Limites e próxima etapa

A fila persiste posições amostradas pelo rastreamento, não todos os eventos brutos de GPS. A validação real foi no MuMu; falta aparelho físico. SQLite é usado em Android/iOS/macOS; a validação foi Android. Web/Windows/Linux ainda usam fila em memória.

Na etapa inicial desta validação, apenas posições pendentes eram recuperadas. A etapa seguinte adicionou recuperação de progresso, horário inicial e histórico, documentada em SESSAO-VALIDACAO.md. Desinstalação/limpeza de dados do aplicativo apaga o armazenamento local.

Sessão completa e encerramento idempotente foram implementados nas etapas seguintes, documentadas em SESSAO-VALIDACAO.md e FINALIZACAO-VALIDACAO.md.

## Ambiente

Ferramentas e caches permanecem no D:. Emuladores Firebase locais são necessários somente para testes; as conexões temporárias Android foram removidas. HTTP local é permitido apenas no manifesto de depuração para o teste; o manifesto de release não recebeu essa alteração. A conta de teste usa app Firebase secundário, preservando a autenticação principal.

Código de validação: tool/offline_device_validation.dart; configuração firebase.offline-tests.json; preparação local test/firebase/seed-offline-device.mjs. Reexecutar em ambiente demo isolado, nunca apontar esse teste para produção.
Verificação final: APK normal (lib/main.dart) reconstruído e reinstalado no MuMu com login principal preservado. Mapa de São Brás visível; consulta autenticada retornou 1 rota, São Brás, somente da conta conectada. GPS pausado e finalização desabilitada antes do início. Serviços Firebase locais encerrados; conexões temporárias removidas.

