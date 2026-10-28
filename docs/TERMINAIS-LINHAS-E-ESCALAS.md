# Terminais, linhas e escalas

## Primeira etapa preparada

A administração geral ganha a seção Terminais e linhas. Um terminal tem nome, código fixo e ID. Uma linha pertence a um terminal e reúne de 1 a 8 percursos existentes, na ordem de atendimento. O limite inicial diz respeito aos percursos agrupados, não ao número de ruas da linha. A geometria existente é reaproveitada sem duplicação.

Códigos de linha são únicos no terminal e podem se repetir entre terminais; o documento usa terminalId:codigo. Criação e alteração usam transação e confirmação da senha administrativa, com auditoria sem credenciais. Não há exclusão definitiva nesta etapa.

O módulo só permite gravação após configuracao_administrativa/terminais.versao = 1, marcador publicado por credencial confiável após verificar a instalação das regras. Moradores e motoristas não leem esses cadastros. Contas com claim terminalId ou adminEscopo=terminal não recebem acesso a esta primeira etapa de administração geral.

IMPORTANTE: essa restrição aplica-se aos novos cadastros, e NÃO representa isolamento completo dos cadastros antigos. Não emitir contas administrativas restritas a terminal antes da segunda etapa de regras. Nenhum login de terminal foi ativado.

Nenhum terminal foi inventado ou criado em produção. Os cadastros de São Brás e do Caminhão 05 permanecem sem terminal até a escolha administrativa. As escalas atuais mantêm seu funcionamento. Cadastro de linha ainda não atribui motorista/caminhão nem envia uma nova linha aos aplicativos.

## Publicação limitada

scripts/prepare_terminal_structure.py aplica somente o bloco de terminais/linhas e os novos tipos de auditoria sobre as regras administrativas vigentes. scripts/publish_terminal_structure.py baixa a fonte efetivamente publicada, prepara uma cópia, preserva backup, verifica se houve mudança concorrente e publica somente quando chamado com --publish, após autorização do usuário.

firestore.terminal-structure.test.rules é uma fonte LOCAL para testes, derivada do rascunho administrativo. Não publicar esse arquivo inteiro: ele também contém funcionalidades locais que não necessariamente estão em produção.

## Próxima etapa: reservas e acesso por terminal

1. Informar o primeiro terminal e revisar a vinculação dos motoristas, caminhões e percursos/linhas existentes. Mudanças exigem confirmação administrativa.
2. Criar uma permissão confiável para administrador geral e administradores vinculados a terminal, com consultas e regras isoladas para todos os cadastros privados.
3. Implementar atribuição por motorista ID + caminhão ID + linha ID + calendário/turno. Usar reservas transacionais no servidor para impedir que dois administradores ocupem o mesmo recurso no mesmo período.
4. Adaptar a resolução de escalas do GPSColetaRL, que hoje utiliza escalaAtualId, antes de permitir múltiplas escalas compatíveis de um motorista ou veículo.
5. Na desativação, liberar apenas reservas da escala cancelada e preservar históricos. Acompanhamento em andamento bloqueia substituições.
6. Para datas de vigência e dias fixos, testar sobreposição inclusiva e calendários diferentes. Não prometer exclusividade com uma consulta seguida de escrita: ela tem condição de corrida.
7. Associar o ponto do morador a uma passagem de coleta da linha, independente do motorista/veículo designado, mantendo distinção entre coleta e deslocamento.

O teste de proximidade no MuMu permanece adiado. O plano gratuito é mantido.

## Publicação verificada — 08/10/2026

Usuário autorizou publicar esta etapa. Cloud Shell Google autenticado publicou o patch sobre o ruleset vigente 1aa5d4c5-841f-49b2-824b-9221708f2229. Novo ruleset: projects/rota-limpa-gps/rulesets/6919f53a-cb22-4005-8162-5bd83cc9c4a3. SHA256 da fonte: 5e394eb76e6a9c11c4a4106eb8bf82c4d57dbdce40fd908a0471af7251f00733. Release e marcador configuracao_administrativa/terminais (versão 1 e ruleset correspondente) verificados por leitura após gravação. Backups da fonte anterior e da release preservados na sessão Cloud Shell como rotalimpa-terminal-base.rules e rotalimpa-terminal-release.json. Nenhum terminal, linha ou vínculo operacional foi criado automaticamente.

## Terminal escolhido e base de reservas — 08/10/2026

O usuário escolheu TERMINAL-01 para São Brás e Caminhão 05. Essa escolha ainda não significa que o documento foi criado ou que vínculos foram migrados em produção.

weekly_resource_reservation.dart prepara chaves globais por recurso/dia/turno (motorista, veículo e linha), evitando que a mudança de terminal esconda conflitos. Sete testes verificam conflitos entre terminais, linha compartilhada, reutilização em outros dias/turnos, imutabilidade e validação do calendário. Trata-se de base local: ainda não há gravação de reservas nem proteção concorrente publicada.

Antes de ativar: integrar leitura/gravação transacional e liberação somente pela escala proprietária; validar reservas nas regras; adaptar o GPS às escalas compatíveis; confirmar o cadastro TERMINAL-01 e revisar IDs reais antes da migração. A vigência por data ainda não faz parte deste modelo semanal; não usar para escalas com intervalo de validade.


## Integração local de atribuição por linha

O formulário Nova escala permite selecionar terminal e linha, mantém a sequência do cadastro e filtra motorista/caminhão pelo terminalId. Rascunhos legados continuam disponíveis. Motorista e caminhão ainda precisam receber vínculo revisado ao TERMINAL-01; não houve migração de produção.

Ativação e cancelamento foram integrados a WeeklyReservationStore, com três documentos globais (motorista, veículo, linha), cada um contendo ocupações dia/turno. Todas as leituras precedem gravações, e a reserva e a escala são alteradas na mesma transação. Liberação remove somente os slots pertencentes à escala cancelada. O desenho anterior de um documento por slot fica como modelo auxiliar, não como armazenamento utilizado.

Atribuições por linha exigem configuracao_administrativa/reservas_semanais.versao=1. Esse marcador NÃO foi publicado e não deve ser criado antes de testar regras com validação getAfter. O módulo não permite substituir silenciosamente uma linha ativa, inclusive pelo reparo histórico de veículo. Esta etapa conserva uma única escala atual por motorista/caminhão; múltiplas escalas compatíveis e isolamento completo por terminal ainda precisam de implementação. GPSColetaRL mantém a resolução atual, que já seleciona os dias da escala única. Nenhum APK novo foi gerado nesta etapa.

Validação: 24 testes de operação e reservas passaram, incluindo cinco casos novos de transação; análise dos arquivos alterados sem problemas. Testes com banco simulado não comprovam autorização nas regras nem concorrência real do Firestore. Regras de reservas e publicação permanecem pendentes.

## Proteção de reservas preparada para publicação

scripts/prepare_weekly_reservations.py aplica apenas reservas_semanais, validação adicional de escalas por linha e bloqueio de alteração de percursos em linha ocupada. A fonte vigente deve ser baixada antes de aplicar; não publicar firestore.weekly-reservations.test.rules inteiro, pois é derivado de rascunhos locais. scripts/publish_weekly_reservations.py conserva backup, verifica mudança concorrente da release e só ativa o marcador depois de verificar a publicação.

Reservas são armazenadas em documentos tipoRecurso_recursoId com mapa ocupacoes e escalaAlteradaId. As regras verificam a escala após a transação, os recursos correspondentes, o calendário e a propriedade dos horários alterados; a escala ativa exige as três reservas. Uma linha ocupada permite alterar nome, mas não a sequência de percursos. O calendário ativo é imutável. Contas administrativas de terminal ainda não foram habilitadas: esta etapa é exclusiva da administração geral.

Os dez testes locais de regras passaram, incluindo sete dias, tentativa de segunda escala, senha antiga, reservas incompletas, cancelamento e linha ocupada. O marcador de reservas continua ausente em produção; publicação depende de autorização específica. Vinculação ao TERMINAL-01 e múltiplas escalas por motorista ainda não foram realizadas. Nenhum dado operacional foi alterado no Firebase.

Validação final desta preparação: 24 testes Flutter + 10 testes do emulador de regras, todos aprovados; análise de cinco arquivos sem problemas. Plataforma administrativa gerada com sucesso após as últimas alterações. Publicação das reservas e migração do TERMINAL-01 continuam pendentes; esta versão exige uma única escala ativa por motorista/caminhão.

## Publicação das reservas verificada — 08/10/2026

Usuário autorizou especificamente a publicação da proteção de reservas. A fonte efetivamente publicada foi baixada e recebeu somente o patch limitado; ruleset anterior 6919f53a-cb22-4005-8162-5bd83cc9c4a3. Novo ruleset ativo: projects/rota-limpa-gps/rulesets/cf8d5923-112d-41ef-b9f5-81e1df95d9cf. SHA256: 45cfad9cf89579d95ce9da632c8d101156e81e07ef3d7d4100275d09f2ac5b68. Release e marcador configuracao_administrativa/reservas_semanais (versão 1, ruleset correspondente) verificados após gravação.

Backups na sessão Cloud Shell: rotalimpa-weekly-base.rules, rotalimpa-weekly-candidate.rules e rotalimpa-weekly-release.json. Nenhum motorista, caminhão, terminal, linha ou escala foi criado/transferido na publicação. Plano gratuito preservado. Próximo passo é conferir TERMINAL-01 e vincular cadastros reais antes da primeira atribuição por linha.

## Conferência do TERMINAL-01 e vínculo por senha

Consulta limitada confirmou TERMINAL-01 ativo, nome Terminal da Pedreira; motorista São Brás (usuarios/y52c1teaYbdK0WT8hQ2vBKPU00N2) e caminhão veiculos/caminhao_05 usam escala_caminhao05_tqs, ativa às terças/quintas/sábados pela manhã, com percurso sao_bras_v1. Ambos ainda estavam sem terminalId.

A plataforma ganhou Vincular motorista e caminhão em Terminais e linhas. A ação exige a senha da conta administrativa via Firebase, grava os dois vínculos na mesma transação e audita cada alteração, preservando a escala e calendário. Bloqueia transferências para outro terminal, atribuições diferentes e acompanhamento em andamento. Não foram feitas gravações privilegiadas para contornar a confirmação por senha; vínculo de produção permanece pendente da confirmação na plataforma.

Validação: 25 testes de operação e catálogo passaram, incluindo quatro casos novos de vinculação.


## Continuidade verificada — 08/10/2026

Vínculos de São Brás e Caminhão 05 ao TERMINAL-01 confirmados em produção. LINHA-01 (Pedreira/Guama) usa percurso 3aGeO3dkPIjcQHTbCLMi, somenteTeste true e liberadoOperacao false. Rascunho escala_terminal01_linha01_caminhao05_tqs salvo sem substituir escala_caminhao05_tqs. Usuário escolheu validar por simulação.

Terminais e linhas agora abre o simulador para percursos exclusivamente de teste. Linhas com várias etapas oferecem seleção em ordem; cada etapa tem uma sessão independente. A conferência manual do catálogo permanece necessária para gerar o teste. O botão não ativa escala, não reserva recursos nem libera operação. Validação ponta a ponta no APK permanece pendente.
