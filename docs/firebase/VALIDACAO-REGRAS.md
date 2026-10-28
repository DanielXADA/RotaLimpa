# Regras por perfil — validação e publicação em 03/10/2026

As regras de firestore.rules foram publicadas pelo console em rota-limpa-gps, banco (default), às 15:36 (UTC-3). O console exibiu a nova versão ativa com estrela. O conteúdo inserido foi comparado ao arquivo local antes de publicar (5409 caracteres, hash de conferência FNV-1a 610952668, normalizando CRLF e bordas).

## Resultado
- 28 testes de regras aprovados no Firestore Emulator com projeto demo-rotalimpa-security e dados fictícios; nenhuma fixture foi enviada ao banco real.
- 64 testes Flutter aprovados; análise estática sem problemas; APK compilado e instalado no MuMu sem apagar o login.
- Depois da publicação, a consulta do aplicativo com a conta conectada retornou 1 rota: São Brás, pertencente à própria conta. A tela voltou ao mapa de São Brás, com GPS pausado e finalização desabilitada até começar.
- Perfis atuais inspecionados: 5 motoristas e 2 cidadãos; São Brás e Centro constam como motorista. Não foram alterados os perfis existentes.
- Nenhum documento de produção foi criado, migrado ou excluído por esta validação.

## Permissões
Motorista: próprio perfil, rotas atribuídas ao e-mail autenticado, própria telemetria e histórico. Não cria/altera atribuições, não acessa outras contas e não promove seu próprio perfil. Novo cadastro público cria cidadão. Perfil ausente/desconhecido não abre o fluxo operacional. Cidadão acessa seus dados pessoais; não recebe rotas operacionais ou localização privada de motoristas.

Cliente administrativo: exige custom claim admin=true, emitida por ambiente confiável; escrever tipo=admin no perfil não concede administração. Nenhuma claim foi criada nesta etapa. O console continua usando suas permissões administrativas IAM. O provisionamento de motoristas deve ocorrer pelo console/servidor confiável, e não pelo cadastro público.

Histórico pessoal pode ser consultado e apagado pelo titular, preservando a função existente no aplicativo. Histórico operacional global é imutável para motoristas. Pings offline confirmados só aceitam reenvio exatamente idêntico. Coordenadas fora dos limites são negadas. Coleções sem regra específica ficam fechadas.

## Compatibilidade e limites
A atribuição por e-mail foi mantida para compatibilidade; a migração para UID permanece no checklist. Alterar e-mail da conta exige atualizar a atribuição administrativamente. Perfis existentes foram criados antes da proteção e precisam continuar sob controle administrativo; esta inspeção não prova a integridade histórica de cada campo.

Registros antigos que guardam nome no campo motoristaEmail não são expostos indiscriminadamente: continuam disponíveis à administração. Veículo ativo com autor antigo/incorreto pode exigir correção administrativa antes de reutilizar o mesmo ID. Não foi feita limpeza automática desses registros.

As regras verificam autorização e formato dos campos principais; não atestam presença física/GPS verdadeiro nem execução real da coleta. A validação de datas ainda acontece no aplicativo. A fila Android foi substituída por SQLite na etapa offline, documentada em ../OFFLINE-VALIDACAO.md. A finalização completa em produção não foi executada para não gerar uma coleta artificial.

Storage não foi habilitado nem teve plano alterado. O console continua pedindo upgrade para usar Storage; este trabalho protege Firestore.

## Reexecutar testes e recuperação
Execute test/firebase/Testar-Seguranca.ps1. As ferramentas, cache npm e JAR do emulador estão no D:. Não é necessário iniciar emulador durante o desenvolvimento normal.

A versão anterior está em docs/firebase/firestore-publicadas-2026-10-03.rules, e o console mantém histórico de versões. Restaurá-la reabriria acesso amplo a qualquer conta autenticada; priorize corrigir uma regra específica. Os arquivos Flutter anteriores estão em D:/Desenvolvimento/backups/seguranca-perfis-2026-10-03.

Referência do método de testes: https://firebase.google.com/docs/rules/unit-tests

## Atualização offline — 03/10/2026, 16:15 (UTC-3)
Pings novos exigem motoristaUid igual à conta autenticada; leitura exige o mesmo UID e reenvio precisa preservar todo o documento. Isso impede sincronizar posições antigas com a identidade de outra conta. Registros antigos sem UID permanecem disponíveis à administração. Clientes antigos que enviam pings sem esse campo precisam da versão atualizada. A atribuição das rotas ainda usa e-mail; sua migração não foi feita.

29 testes de regras passaram. O texto publicado foi conferido contra firestore.rules por SHA-256. Backup anterior: firestore-publicadas-antes-offline-2026-10-03.rules. Teste Android isolado confirmou envio e leitura com essas mesmas regras, em ambiente local.

## Finalização — 03/10/2026, 17:09 (UTC-3)
32 testes aprovados. Acrescentada verificação de IDs ausentes em histórico operacional e veículos ativos para a transação de encerramento. Documentos existentes e históricos pessoais seguem protegidos. Texto publicado corresponde a firestore.rules. Backup anterior: D:/Desenvolvimento/backups/finalizacao-2026-10-03/firestore.rules. Validação Android e limites em ../FINALIZACAO-VALIDACAO.md.

