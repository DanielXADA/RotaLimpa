# Migração da escala de São Brás para UID — 04/10/2026

## Resultado publicado

São Brás agora usa a escala escala_caminhao05_tqs, vinculada ao UID da conta existente. O perfil recebeu fonteEscalas = uid e escalaAtualId = escala_caminhao05_tqs. O aplicativo deixa de consultar rotas por e-mail para essa conta e consulta a escala, o veículo e os percursos separados. Cadastro inválido ou sem acesso gera erro; não há fallback silencioso para a rota antiga.

Criados no Firebase:
- veiculos/caminhao_05: nome Caminhão 05 e ativo true.
- percursos/sao_bras_v1: São Brás, estimativa anterior de 3h e os mesmos 13 pontos.
- escalas/escala_caminhao05_tqs: motoristaUid, motorista, caminhão, turno Manhã, dias [2,4,6], horário variável, status Ativa e uma etapa de São Brás.

Etapas e geometria aceitam arrays estruturados ou JSON. Foram usados etapasJson e pontosJson para cadastrar fielmente pelo console. rotasIds e percursosIds são listas administrativas para autorização e são conferidas pelo modelo contra as etapas. Nenhuma localização GPS de execução foi adicionada a esses cadastros.

O documento rotas/rota_sao_bras_001 foi preservado como referência de compatibilidade. Nenhum histórico foi apagado ou reescrito. Teste compara o conteúdo que identifica a sessão antes e depois: a migração conserva o ID e os campos antigos, evitando invalidar o progresso existente.

## Regras e identidade

Regras publicadas em 04/10/2026 às 10:49 (UTC-3). O editor foi comparado ao backup antes da alteração e ao arquivo local antes de publicar. O console confirmou a nova versão ativa.

Motoristas só leem escalas do próprio UID. Percursos e caminhões são consultados por ID e precisam estar na escala indicada pelo perfil. Motoristas não criam nem alteram escalas, catálogos ou a ponte administrativa do perfil. Contas ainda não migradas continuam no caminho antigo por e-mail, coberto pelos testes de compatibilidade.

Telemetria de veículo ativo e novos recibos operacionais incluem motoristaUid. Documentos com UID exigem esse proprietário; documentos antigos sem UID mantêm o tratamento anterior por e-mail. O e-mail da escala permanece como informação de registro, sem substituir a propriedade por UID nos novos documentos. Histórico pessoal já permanece sob usuarios/{uid}/historico_rotas.

A autorização da rota e do caminhão, no fluxo migrado, vem da escala; mudar o caminhão de uma escala futura não exige recriar a geometria do bairro. Não alterar uma escala durante operação ou com encerramento pendente: a revogação pode impedir sincronização e exige revisão administrativa, conservando os dados locais.

## Validação realizada

- 116 testes Flutter aprovados; análise estática sem problemas.
- 40 testes das regras aprovados com dados fictícios no Firebase local.
- Testes cobrem UID após mudança do e-mail, leitura de catálogos, isolamento, autoria dos novos históricos e telemetria, bloqueio de autoatribuição e compatibilidade.
- APK normal compilado e instalado no MuMu com os dados mantidos.
- Após ativação, a conta existente carregou a entrada de escala. Como 04/10 é domingo, mostrou ausência de coleta hoje.
- Consulta semanal mostrou somente São Brás, terça/quinta/sábado, Caminhão 05, Manhã e horário conforme os atendimentos anteriores.
- Nenhuma coleta real foi iniciada ou encerrada para testar a migração.

## Backups e recuperação

Backup de código, regras anteriores e capturas textuais dos cadastros anteriores:
D:/Desenvolvimento/backups/escala-uid-2026-10-04

Pacote exato de novos documentos e campos de perfil:
docs/firebase/migracao-saobras-uid-2026-10-04.json

Provas:
C:/Users/edwar/.codex/visualizations/2026/10/02/01a0fe67-3e02-7660-bdec-9d7a143c5b92/perfil-saobras-uid.png
D:/Desenvolvimento/temporarios/uid-semana.png

Para reverter somente essa conta, a administração pode definir fonteEscalas = email, preservando os novos cadastros e o documento antigo. Não restaurar regras antigas enquanto houver clientes enviando os novos campos de UID; corrigir uma regra específica é preferível. Não limpar dados locais ou desinstalar o aplicativo.

## Próximos passos e limites

Somente São Brás foi migrada. O modelo inicial usa uma escala atual por motorista, que pode conter vários bairros. Vários turnos/escala no mesmo dia e substituição de equipe durante execução ainda precisam de fluxo próprio.

A execução diária e os históricos seguem por etapa, com IDs de operação separados; não existe conclusão agregada automática da escala. O veículo ativo ainda usa o nome antigo como chave para compatibilidade. Não renomear veículos em operação; migrar essa chave para o ID estável em etapa posterior.

Pedreira → Marco → Canudos continua referência simulada, sem inclusão na escala real. A conexão até São Brás e as restrições operacionais ainda devem ser validadas. Nenhum plano pago ou Storage foi habilitado. Ferramentas, app e caches continuam no D:.
