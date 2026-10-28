# Gestão administrativa de escalas e revisão de percursos — 05/10/2026

## Funcionalidades

A aba Escalas agora permite escolher um motorista cadastrado, veículo ativo, dias fixos e turno, adicionar os percursos existentes e alterar a ordem de atendimento. O horário de chegada continua variável. Salvar cria uma escala em Rascunho e não altera perfil, veículo, rotas operacionais ou atribuição atual do motorista.

A aba Percursos agora apresenta revisão do traçado cadastrado, número de pontos e estimativa existente. A liberação exige confirmação humana da conferência operacional. O desenho esquemático não valida sinalização, obras, acessos, cobertura de coleta ou tamanho do caminhão. Nada foi homologado automaticamente nesta etapa.

Na liberação, a transação compara geometria, bairro e estimativa atuais com o que foi aberto na tela; alteração concorrente exige nova revisão. Geometria sem ao menos dois pontos distintos não é liberada. Liberação registra liberadoOperacao=true e revisadoEm do servidor. Um futuro editor de geometria deve invalidar a liberação quando modificar o trajeto.

## Ativação administrativa

A ação Ativar escala apresenta confirmação e executa uma transação. Requer rascunho, perfil de motorista, veículo ativo e todos os percursos liberados para operação. Bloqueia veículo reservado por outra escala ativa e acompanhamento em andamento nos veículos verificados.

A transação materializa rotas ordenadas e vincula fonteEscalas=uid/escalaAtualId no perfil do motorista, reserva o veículo e ativa a escala. Cancela apenas a escala anterior do mesmo titular e libera sua reserva antiga quando aplicável. Não altera histórico ou geometria. Rascunhos têm status próprio e, se lidos por engano como atribuição, materializam etapas indisponíveis.

O aplicativo do caminhão já consulta perfil, escala, veículo e percursos por UID através de RouteService. Depois da ativação administrativa ele precisa atualizar/recarregar sua escala; atualização automática de uma operação aberta não foi adicionada. Histórico e fila offline permanecem como antes. Para contas antigas sem escala por UID, revisar a atribuição e os veículos legados antes da migração operacional; não foi feita migração em massa.

## Validação e estado real

Oito testes específicos cobrem sequência/calendário imutáveis, rascunho que preserva atribuição, ativação atômica simulada, bloqueios de veículo/curso/perfil, substituição do titular, formulário, revisão concorrente e confirmação humana de liberação. As transações nesses testes utilizam um substituto em memória que aplica escritas somente após sucesso e rejeita leituras depois de escritas; não são execução de ativação no Firebase de produção.

Regras Firestore existentes já reservam escrita de escalas, perfis operacionais, percursos e veículos à administração. Nenhuma regra ou permissão foi modificada nesta etapa. Nenhuma escala foi ativada nem percurso liberado automaticamente no projeto real. Resultado da suíte completa, compilação e conferência web registrado ao final.

## Próximas melhorias

- Cadastro/edição de percursos com apoio de mapa e invalidação da liberação ao alterar geometria.
- Cadastro/gestão de veículos e acesso interno dos equipamentos da frota; os catálogos existentes foram reaproveitados nesta etapa.
- Validação operacional e ativação de escala de teste adequada, com conferência no aplicativo do caminhão.
- Atualização controlada da escala no equipamento e acompanhamento público aprovado por sessão.
- Resolução de reservas antigas, cancelamento/desativação e histórico de alterações no painel.

Cronograma público, cidadão, cadastro, CPF pendente de ativação e plano gratuito permanecem no fluxo existente. O aplicativo do caminhão continua separado do produto público; distribuição interna e gestão dos equipamentos ainda precisam ser configuradas.

## Resultado final da etapa

Análise sem avisos, 195 testes Flutter aprovados e administração web compilada em release. Painel local em http://127.0.0.1:8090/ atualizado, com sessão administrativa preservada.

Conferência real pelo navegador: formulário incompleto rejeitado; cadastro existente carregado para motorista, Caminhão 05 e percurso São Brás; seleção de terça/quinta/sábado e turno manhã; sequência exibida com liberação inicialmente pendente. Um rascunho foi salvo pela interface no Firebase real. A aba Escalas confirmou esse rascunho e a escala anterior Motorista São Brás ainda Ativa, sem trocar a atribuição do motorista.

Revisão visual do percurso mostrou 13 pontos, estimativa cadastrada de 3h e botão de liberação desabilitado sem confirmação. O assistente não confirmou liberação nem executou ativação. Em conferência posterior da interface, o percurso já constava “Liberado para novas escalas”; a causa dessa alteração externa não foi verificada. A escala nova continuava Rascunho e a anterior Ativa. Esse estado não equivale a certificação de condições das vias ou do caminhão pelo assistente.

Painel deixado na aba Escalas. Evidência: D:\Desenvolvimento\temporarios\admin-escalas-validacao.png. A ativação operacional e o recebimento real da nova atribuição pelo aplicativo do caminhão permanecem sem teste nesta etapa; somente criação do rascunho foi validada em produção. As regras de produção não foram alteradas.

## Validação no equipamento — 05/10/2026

O pacote interno br.com.rotalimpa.caminhao já estava instalado e autenticado no MuMu. A tela Minha escala foi atualizada e apresentou corretamente nenhuma escala para hoje (segunda-feira). Em Minhas Rotas da Semana, também após atualização, foi recebido São Brás: terça, quinta e sábado; Caminhão 05; turno Manhã; horário conforme as rotas anteriores; estimativa 3h; status Pendente. Não foi iniciada coleta nem ativado o novo rascunho nesta conferência. Isso valida a leitura da atribuição existente no equipamento, não a substituição pela nova escala administrativa. Evidência: D:Desenvolvimento	emporarioscaminhao-semana-validada.png e XML correspondente. Próxima validação: substituição controlada da escala e recebimento no equipamento, preservando operações abertas.

## Correção de vínculo de veículo entre contas — 05/10/2026

Conta do equipamento confirmada pelo usuário: Motorista São Brás (saobras@empresa.com). Perfil y52c1teaYbdK0WT8hQ2vBKPU00N2 permanece fonteEscalas=uid, escalaAtualId=escala_caminhao05_tqs. No painel havia outra escala ativa, uTg4eVhRlHVQtLj9iZ4C, de Daniel Lucas (oAKfNV7yKjUKdBPWatbNzzHOMxA3), reservada no Caminhão 05. O usuário autorizou manter a conta São Brás e substituir a atribuição conflitante. A coleção veiculos_ativos estava vazia na conferência; nenhuma coleta foi iniciada.

O console Firebase falhou ao tentar salvar o cancelamento, sem confirmar alteração. Foi preparada a ação Usar esta escala no veículo no painel: transação valida a escala ativa, vínculo atual do titular, veículo disponível, percursos e ausência de acompanhamento aberto; cancela a escala atualmente reservada quando ativa e suas rotas materializadas correspondentes; reserva o veículo para a escala escolhida. Histórico e geometria não são modificados. A ação exige confirmação na interface, além das verificações na transação. Ela resolve reservas conflitantes conhecidas; não é uma migração em massa nem varredura de todas as escalas antigas sem reserva.

Cadastros antigos sem nome passam a usar e-mail no catálogo. Seletores mostram nome e e-mail para diferenciar contas. Dez testes específicos aprovados e análise sem avisos. Aplicação real e conferência final serão registradas após a compilação.

Resultado real: ação confirmada no painel para Motorista São Brás; Daniel Lucas na escala uTg4eVhRlHVQtLj9iZ4C passou a Cancelada. Console Firebase confirmou veiculos/caminhao_05.escalaAtualId=escala_caminhao05_tqs. Conta do aplicativo confirmada na gaveta como saobras@empresa.com. Escala semanal atualizada no equipamento e permaneceu São Brás, terça/quinta/sábado, Caminhão 05, Manhã e horário conforme rotas anteriores. O calendário original foi preservado; não foi forçada coleta de segunda-feira. Nenhuma coleta iniciada. Evidência administrativa: D:\Desenvolvimento\temporarios\saobras-atribuicao-corrigida.png. XML do equipamento: D:\Desenvolvimento\temporarios\caminhao-confirmado.xml. Análise limpa, dez testes específicos e compilação web concluídos.
