# Auditoria inicial do Firebase

Data: 03/10/2026. Projeto: rota-limpa-gps.
Acesso ao Console do Firebase confirmado após autenticação feita pelo usuário. Isso não autentica automaticamente ferramentas locais ou CLI.

## Firestore — prioridade alta

Regra ativa identificada no console: versão marcada com estrela de 18/08/2026 às 17:28, conforme horário exibido. A cópia em firestore-publicadas-2026-10-03.rules preserva o conteúdo com indentação normalizada.

A regra permite leitura e gravação de qualquer documento quando request.auth não é nulo. Não há restrição por UID, e-mail, motorista, coleção, atribuição da rota ou tipo de perfil. Assim, uma conta autenticada pode acessar registros de outras contas por um cliente modificado, independentemente dos filtros implementados no aplicativo. A regra também não impede alterações no campo de perfil.

Não foram realizadas gravações, exclusões, testes invasivos ou publicação de regras. Esta constatação vem da leitura da regra, não de exploração contra dados reais.

## Storage

O console mostra “Para usar Storage, faça upgrade do plano de preços do seu projeto”. Não apresentou buckets nem editor de regras nesta sessão. Portanto, regras de Storage não foram auditadas. Nenhum plano de preços foi alterado.

## Próximos passos

1. Preparar regras por coleção compatíveis com os fluxos atuais: rotas, usuarios, usuarios/{uid}/historico_rotas, veiculos_ativos e historico_rotas.
2. Separar leitura/gravação do próprio usuário da administração da escala e impedir promoção de perfil pelo próprio cliente.
3. Definir visibilidade permitida para cidadãos e supervisores; evitar liberar telemetria precisa e perfis completos a todos os usuários.
4. Testar uma conta de motorista, outra conta, cidadão e acesso sem autenticação em ambiente isolado/simulador antes da publicação.
5. Revisar a versão concreta das regras e o impacto nos clientes antes de publicar no banco usado pelo aplicativo.

Fonte consultada: https://console.firebase.google.com/project/rota-limpa-gps/firestore/databases/-default-/security/rules