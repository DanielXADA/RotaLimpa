# Evolução operacional — iniciado em 23/10/2026

Última atualização: 04/11/2026, Rota Limpa 1.2.14/18; administração preservada em 1.2.13/17.

## Situação atual

- [x] Integrar as referências do aplicativo do morador: boas-vindas, cadastro guiado, orientação do ponto, quatro abas, programação real, avisos locais por conta, perfil editável, preferências de aparência, configurações Android, acompanhamento e feedback confirmado. Corrigir disputa entre consultas de CEP e descarte de controladores do diálogo de edição. 466 testes Flutter, dois de integridade e análise sem problemas. Ver FRONTEND-MORADOR-STITCH-2026-11-04.md.
- [x] Publicar Rota Limpa 1.2.14/18 no GitHub Releases, conferir download integral e SHA-256 dos anexos e publicar página de instalação/manifesto/checksum no Hosting. Administração 1.2.13/17 e main preservadas. Plano gratuito mantido; APKs não são hospedados no Firebase Spark.
- [ ] Instalar a revisão 1.2.14/18 em aparelho e conferir novamente o ciclo com GPS físico. Não há aparelho conectado nesta entrega. Avisos com aplicativo fechado continuam pendentes de infraestrutura adequada.

- [x] Aproveitar a referência Rota Limpa Belém: agenda semanal calculada pelos cadastros, navegação entre semanas, filtro por terminal, lista ou grade por turno, busca rápida de telas, busca tolerante a acentos, resumo geométrico do editor, prioridade na central de alertas, filtros da programação por ponto e contagem na Lixeira. 454 testes Flutter aprovados e análise sem problemas; nenhum módulo simulado de sensores, hospitais ou disparos externos foi ativado. Ver FRONTEND-BELEM-2026-11-03.md.

- [x] Analisar os 13 módulos da referência Urban Sanitation Operations e integrar funcionalidades sustentadas pelos dados existentes: mapa com busca/filtros, ampliação e enquadramento; relatórios de encerramentos; revisão de amostras GPS gravadas; respostas dos moradores; período, paginação e CSV. Excluir comandos fictícios, sensores e indicadores inventados. Corrigir simulações no painel real e pendência indevida de veículo em escala reivindicável. 442 testes na suíte completa, 25 na bateria focal final e 7 JavaScript aprovados. Ver INTEGRACAO-URBAN-SANITATION-2026-11-03.md.

- [x] Analisar as 13 telas do ZIP do Stitch e aplicar os padrões compatíveis à plataforma: menu agrupado e recolhível, cabeçalhos e indicadores compartilhados, filtros de escalas/percursos, cadastros com detalhe e cartões no celular, mapa amplo com controles laterais, planejamento da frota no menu, terminais em grade, programação/diagnóstico e busca na Lixeira. 432 testes Flutter aprovados e análise sem problemas. Fontes locais, sem novo commit/push. Ver FRONTEND-ADMIN-STITCH-2026-11-03.md.

- [x] Transformar Arquivo e cancelamentos em Lixeira, adicionar Excluir nos cadastros e permitir restauração ou remoção física com confirmação pelo nome, autenticação recente e etapas retomáveis. Login do motorista tratado em sessão isolada, sem alterar o administrador. Publicação web 1.2.9/13 e regras verificadas; 427 testes Flutter e 143 de segurança/integração aprovados, análise sem problemas. Ver LIXEIRA-ADMINISTRATIVA-2026-10-28.md. Sem atualização da main.

- [x] Excluir quatro motoristas, incluindo dois arquivados, quatro contas de autenticação, dois veículos e três percursos arquivados autorizados; retirar atribuição antiga sem afetar moradores, administradores e percursos ativos. Conferência final sem cadastros alvo restantes.
- [x] Aplicar o nome GPS RL no Android, títulos, orientações e crachás, preservando o identificador do aplicativo; 415 testes Flutter, quatro testes de impressão e análise sem problemas. Fontes mantidas locais, sem atualização da main, conforme pedido. Ver LIMPEZA-E-GPS-RL-2026-10-28.md.

- [x] Implementar aparelho fixo por caminhão, vínculo administrativo com identificação mínima, exibição do caminhão no GPSColetaRT e acompanhamento da operação por aparelho. Reserva atômica no servidor, pausa mantém bloqueio, recibo libera e revogação/arquivamento não interrompem coleta. Ver APARELHO-FIXO-CAMINHAO-2026-10-28.md.
- [x] Publicar administração e APK GPSColetaRT 1.2.7/11, conferir integridade online e publicar regras compiladas sobre a base conhecida. Validação: 415 testes Flutter e 129 de segurança; análise sem problemas.
- [ ] Vincular o primeiro aparelho ao caminhão confirmado pelo operador e validar a operação física após a atualização.

- [x] Imprimir crachá pela área protegida de credenciais: nome, ID, senha e QR vetorial, com impressão ou PDF pelo navegador. Administração web 1.2.6/10; APKs e regras inalterados. Validação: 412 testes Flutter, quatro JavaScript, análise sem problemas e revisão visual do PDF A4 com dados fictícios. Ver IMPRESSAO-CRACHA-2026-10-28.md.

- [x] Área protegida de credenciais dos motoristas: persistência para novos cadastros, vínculo de senha conhecida, reexibição de QR, renovação de ID/senha com mesmo UID, retomada de falha e auditoria sem segredos; contas antigas sem senha exigem recuperação assistida. Validação: 405 testes Flutter e 117 de segurança/integração. Ver CREDENCIAIS-MOTORISTAS-2026-10-28.md.

- [x] Revisar o frontend do morador: hierarquia visual, programação semanal por ponto, ações de acesso rápido e estados de acompanhamento; telas pequenas, fonte ampliada e navegação verificadas. Suíte atual: 391 testes aprovados e análise sem problemas. Rota Limpa 1.2.4 (código 8) instalado no MuMu. Ver FRONTEND-MORADOR-2026-10-27.md.

- [x] Navegação mais limpa no GPSColetaRT: orientação compacta, faixa inferior com ações essenciais e detalhes sob demanda.
- [x] Verificação dessa alteração: 381 testes Flutter aprovados e análise estática sem problemas, incluindo telas pequenas, fonte ampliada, paisagem e confirmações operacionais.
- [x] GPSColetaRT 1.2.2 (código 6) compilado, instalado no MuMu e conferido visualmente, preservando os dados existentes.
- [x] Ciclo diário validado com Auth/Firestore locais no MuMu: reserva anterior ao GPS, segunda sessão bloqueada, retomada com início preservado, quatro avisos, recibo idempotente, históricos, retirada do veículo ativo e feedback confirmado no servidor.
- [x] Corrigir rejeição intermitente por diferença mínima de relógio: margem limitada a dois segundos, mantendo a espera no leitor e os limites de idade/precisão/autorização; 387 testes Flutter e 104 das regras aprovados, análise estática sem problemas.
- [x] Produtos 1.2.3 (código 7) instalados no MuMu, dados preservados e permissão de notificações conferida; administração publicada, versão e SHA256 do arquivo web confirmados online.

- [x] Diagnóstico administrativo publicado e conferido online.
- [x] Programação oficial consolidada por ponto de coleta; referências por bairro separadas.
- [x] Cancelamento de escalas sem veículo publicado, com liberação do motorista e preservação do histórico.
- [x] Regras publicadas e conteúdo da plataforma online conferidos com a versão compilada.
- [x] Validação da revisão dos alertas: 376 testes Flutter e 102 testes das regras correntes aprovados; análise estática sem problemas.
- [x] Após acrescentar a simulação integrada: suíte Flutter completa 377/377 e análise estática sem problemas. As regras permaneceram inalteradas nesta etapa; bateria anterior 102/102 preservada.
- [x] Atualizar e confirmar no MuMu Rota Limpa e GPSColetaRT 1.2.1 (código 5), preservando os dados existentes.
- [ ] Validar os dois aplicativos de produção com GPS físico; o ciclo controlado dos repositórios no MuMu já foi concluído.
- [ ] Resolver os dois vínculos antigos identificados na auditoria, após revisar o impacto nos moradores.
- [x] Atualizar os sete testes legados de acompanhamento público, sem relaxar permissões: suíte geral 58/58 e bateria combinada 102/102 aprovadas.
- [x] Conferir os cadastros do atendimento por leitura: ponto, aprovação, vigência, calendário de hoje, escala e motorista consistentes.
- [x] Identificar a diferença no MuMu: conta Dux aberta, escala atribuída a Eduardo Castro. Usuário escolheu manter Eduardo Castro e a atribuição atual.
- [x] Habilitar e conferir a permissão Android de notificações do Rota Limpa no MuMu.
- [x] Conferir a entrada feita pelo usuário como Eduardo Castro: escala, veículo 01 e percurso Canudos/São Brás aparecem no GPSColetaRT.
- [x] Conferir o ponto real contra a geometria aprovada: passagem existente, rua correspondente e lado atendido, sem publicar coordenadas.
- [x] Conferir a localização exata autorizada pelo usuário no Android: permissões fina e aproximada concedidas; mapa aberto em São Brás e indicação de veículo dentro da rota. Orientação parada e progresso 0%.
- [x] Validar simulação local identificada no MuMu: quatro avisos registrados no Android, disponibilidade do acompanhamento conforme etapa, retirada após passagem e feedback local. Pacote separado, sem alterar escala ou gravar coleta.
- [x] Validar contrato Firebase local no MuMu com dois clientes autenticados distintos: publicador do motorista, leitores do morador, quatro avisos no canal nativo operacional do pacote de teste, bloqueio de escrita indevida e feedback confirmado no servidor isolado.
- [ ] Validar integração pelo Firebase entre GPSColetaRT e Rota Limpa e gravação real de feedback; o teste local não comprova esse fluxo nem avisos com app fechado.

## Quarta entrega — execução diária e retomada

Execução desta etapa:

1. [x] Definir a execução diária separada da escala: início, pausa, retomada e conclusão; cancelamento prévio pertence à escala, revogação bloqueia a sessão local.
2. [x] Reservar o início no servidor em uma transação, antes da primeira posição GPS, evitando início simultâneo ou conflito com cancelamento no protocolo novo.
3. [x] Fazer o GPSColetaRT reconhecer revogação confirmada da escala e interromper uma sessão local que perdeu a autorização.
4. [x] Priorizar pendências locais antes de novas ofertas, mantendo o progresso e a identidade na retomada.
5. [x] Validar início, concorrência, pausa, revogação e encerramento com testes; testes anteriores de perda de conexão e finalização recuperável continuam aprovados.
6. [x] Compilar o GPSColetaRT e a administração, publicar as regras e o Hosting, instalar o APK e conferir a abertura no MuMu.
7. [ ] Validar o fluxo operacional dos dois produtos com GPS físico, acompanhamento do morador e encerramento. A entrada como Eduardo Castro e a localização já foram conferidas; o ciclo de repositórios com escala fictícia passou no ambiente isolado, incluindo recibo e feedback.

O protocolo novo bloqueia o cancelamento desde a reserva, antes da primeira telemetria. Aplicativos antigos continuam exigindo atualização; a confirmação com execução real e a recuperação administrativa de reservas abandonadas permanecem pendentes. Detalhes em [EXECUCAO-DIARIA-2026-10-24.md](EXECUCAO-DIARIA-2026-10-24.md).

## Próximas prioridades

1. [x] Preparar e executar validação controlada com escala fictícia válida, reserva diária, retomada, quatro avisos, recibo e feedback, em ambiente isolado. Execução com GPS físico e aplicativos de produção continua pendente. Ver VALIDACAO-CICLO-COMPLETO-2026-10-27.md.
2. [x] Atualizar os sete cenários legados e verificar início, retomada, conclusão, sessões e privacidade do canal público.
3. [ ] Implementar a recuperação administrativa de execução abandonada, sem apagar progresso ou liberar reservas silenciosamente.
4. [ ] Avançar a persistência das etapas dos alertas por execução/ponto; notificações em segundo plano continuam dependendo da avaliação de infraestrutura e custos.

A próxima entrega de implementação é o item 3. A revisão deve distinguir falta
de atualização de abandono confirmado, exigir motivo e confirmação administrativa,
preservar progresso/histórico e registrar a interrupção sem marcar coleta realizada.
A liberação de recursos deve ser atômica com a revogação da execução antiga.
O horário da execução diária não serve sozinho como prova de abandono: ele não
é renovado em cada GPS. Conferir também telemetria privada, amostra pública e
atividade recente; uma coleta longa em andamento não pode ser interrompida por
uma reserva antiga. Pendências do aparelho devem continuar preservadas após
qualquer intervenção administrativa.

## Quinta entrega — revisão dos alertas (24/10/2026)

- [x] Migrar os sete testes legados para o contrato atual e acrescentar verificações do ciclo do evento público.
- [x] Tornar início e transições do evento público transacionais, com conferência da sessão e preservação do início na retomada.
- [x] Publicar conclusão após o histórico operacional e impedir que um fechamento atrasado a transforme em pausa.
- [x] Remover o mapa após conclusão correspondente, sem presumir passagem no ponto.
- [x] Separar ocorrências por sessão e dia de Belém; permitir GPS mais novo como contingência para evento atrasado e rejeitar retorno de sessão antiga.
- [x] Aprovar 376 testes Flutter, 102 testes das regras e a verificação adicional do ponto cadastrado; análise estática sem problemas.
- [x] Publicar e conferir as regras e atualizar os dois APKs no MuMu para 1.2.1 (código 5).
- [x] Validar quatro avisos e feedback local em aplicativo separado no MuMu, conforme a simulação escolhida pelo usuário. Três testes direcionados adicionais passaram, análise completa sem problemas.
- [x] Avançar do teste em memória ao contrato Firebase no dispositivo, com Auth/Firestore locais e regras atuais: quatro estágios entregues, conclusão pública confirmada, feedback persistido e conta de morador impedida de publicar GPS.
- [ ] Concluir a validação integrada entre os aplicativos com fluxo Firebase, GPS válido e feedback persistido; não marcar simulação local como coleta real.

Detalhes, evidências e limites: [VALIDACAO-ALERTAS-2026-10-24.md](VALIDACAO-ALERTAS-2026-10-24.md).

## 1. Diagnóstico e programação oficial (primeira entrega)

- [x] Mapear as fontes atuais: calendário principal por `programacao_pontos`; cronograma por bairro ainda administrado separadamente.
- [x] Centralizar a entrada do diagnóstico em Central de alertas, por e-mail do morador.
- [x] Consultar explicitamente o servidor, sem alterar dados nem enviar alertas.
- [x] Conferir ponto, associação, rua/lado, revisão publicada, calendário, vigência, dia de Belém, escala, início de execução e GPS público.
- [x] Separar pendência, condição atendida e espera operacional.
- [x] Não apresentar erro de consulta do calendário como ausência de programação.
- [x] Esclarecer na administração que cronogramas por bairro são referências e não aprovam atendimento ou alertas.
- [x] Publicar o painel e validar o diagnóstico online com uma conta real, somente leitura.
- [x] Migrar o acesso a cronogramas por bairro para Referências por bairro; calendário oficial do app exclusivamente por ponto, com dados antigos preservados.
- [x] Auditar a programação publicada: um vínculo consistente e dois vínculos antigos com revisão necessária, sem alterações automáticas.
- [ ] Corrigir as divergências encontradas com prévia do impacto e preservação dos vínculos válidos.
- [x] Identificar documentação histórica do cronograma e painel com aviso sobre o fluxo atual e documentar a fonte oficial.

## 2. Fluxo operacional

- [ ] Formalizar planejamento, escala e execução diária como estados separados.
- [ ] Guiar administração: percurso → cobertura → dias/turno → disponibilidade → acompanhamento.
- [ ] Guiar motorista: login → assumir escala → conferir → iniciar → concluir.
- [x] Priorizar pendências locais e retomada no mesmo aparelho antes de novas ofertas; bloquear abandono de execução reservada no servidor.
- [ ] Orientar substituição de motorista, atraso, pausa e conclusão parcial sem perder histórico.
- [x] Corrigir e validar cancelamento administrativo de escalas reivindicadas sem veículo, com liberação atômica, bloqueio de acompanhamento persistido e preservação do histórico. Ver CANCELAMENTO-ESCALAS-2026-10-24.md.
- [x] Reservar o início da execução diária atomicamente no protocolo novo e tratar revogação confirmada no aplicativo do motorista.
- [ ] Criar recuperação administrativa de execução abandonada, com revisão do progresso, autorização e auditoria.
- [x] Atualizar os sete cenários legados de acompanhamento público para o contrato atual e executar a suíte geral sem falhas.
- [ ] Mostrar impedimentos de ativação com ação corretiva e contexto.

## 3. Alertas confiáveis

- [ ] Centralizar decisões de aviso no servidor, mantendo rua, lado, progresso e precisão.
- [ ] Persistir etapas por execução/ponto para evitar repetição após reconexão.
- [ ] Entregar início, acompanhamento liberado, preparação do descarte e passagem com feedback.
- [ ] Configurar FCM e ciclo de registro/revogação dos tokens por dispositivo.
- [ ] Diferenciar decisão, envio e evidência de recebimento; não prometer entrega garantida.
- [ ] Mostrar GPS desatualizado e encerrar acesso ao acompanhamento após passagem confirmada.
- [ ] Histórico de avisos dentro do app e feedback recuperável após reconexão.
- [x] Corrigir evento público de conclusão, preservação do início na retomada e proteção contra pacotes atrasados de outra sessão.
- [x] Evitar reutilizar aviso de início de ontem e estado de passagem da sessão anterior.
- [x] Validar automaticamente as quatro etapas com GPS associado à rua e contrato público, sem disparar avisos operacionais.
- [ ] Persistir a retentativa do evento público de encerramento quando a rede falhar após a confirmação do histórico.
- [ ] Validar limites/custos da infraestrutura antes de habilitar notificações em segundo plano.

## 4. Desempenho e custos

- [ ] Medir leituras, inicialização, renderização dos mapas, bateria e tamanho dos pacotes.
- [ ] Consultas sob demanda por seção/terminal e operação ativa.
- [ ] Paginação de históricos, arquivos e catálogos extensos.
- [x] Paginar a nova programação em 20 vínculos e consultar somente ao abrir/atualizar; eliminar a assinatura global do cronograma por bairro no painel.
- [ ] Atualizar marcadores sem reconstruir o mapa completo.
- [ ] Ajustar frequência da telemetria com precisão e bateria medidas em campo.
- [ ] Cache, limites de consulta e tratamento de indisponibilidade dos serviços cartográficos.

## 5. Compatibilidade e distribuição

- [ ] Planejar assinatura Android definitiva, incluindo transição das instalações existentes.
- [ ] Versão crescente, identificação visível e atualização padronizada de cada produto.
- [ ] APK por arquitetura / App Bundle conforme canal de distribuição.
- [ ] Validar aparelhos modestos, versões Android, permissões, rede instável e economia de bateria.
- [ ] Substituir QR com senha por credencial revogável; bloquear crachá perdido.
- [ ] Ambiente de homologação separado da produção.
- [ ] Controle de versão privado e verificações automáticas antes de publicar.
- [ ] Monitorar falhas sem registrar senhas, CPF ou posição precisa desnecessariamente.
- [ ] Planejar atualização isolada das dependências e ferramentas de compilação.

## Critério de conclusão da primeira entrega

Análise estática e testes de domínio/interface; build administrativo correto; validação online somente leitura. O diagnóstico é um retrato da consulta, não comprova entrega de notificações nem substitui regras do Firestore. Não amplia permissões de leitura e não oferece consulta pública de moradores. Cada linha é avaliada individualmente para manter atendimentos diferentes no mesmo dia.

Validação local da primeira entrega: 335 testes Flutter aprovados (9 novos), análise estática sem problemas. Cenários incluem ponto alterado, revisão/calendário divergentes, escala cancelada, recurso ausente, calendário no fuso de Belém, catálogo de teste, posição antiga e sessão de outro percurso. A interface distingue falha de consulta de ausência de associação.

Publicação de Hosting concluída em 23/10/2026. Validação no navegador autenticado às 23h50 (UTC−3): conta do morador informada na conversa, ponto e associação correspondentes, geometria/lado válidos, vínculo e calendário consistentes, vigência e dia previstos, escala/recurso ativos. Execução e GPS recente em espera na consulta. Nenhum aviso disparado nem cadastro alterado. Evidência local: `build/diagnostico-online.png`.

Na primeira entrega, a correção do calendário estava somente nas fontes e a consolidação administrativa permanecia pendente. Essas duas etapas avançaram na segunda entrega descrita abaixo: consolidação publicada e APK novo gerado. A instalação e validação desse APK em aparelho continuam pendentes.

## Segunda entrega — 24/10/2026

Consolidação administrativa publicada e validada online, com 345 testes aprovados e análise sem problemas. Referências por bairro separadas; cronograma do cidadão com fonte única por ponto; paginação e mensagens de erro verificadas. Auditoria encontrou um vínculo consistente com o cadastro e dois vínculos antigos pendentes, sem alterações automáticas. Detalhes e limites em CONSOLIDACAO-PROGRAMACAO-2026-10-24.md.

- [x] Gerar APK Rota Limpa 1.1.1 (código 3), com as correções de calendário e retentativa.
- [x] Conferir pacote, versão, requisitos Android e hash do APK.
- [x] Confirmar esta versão instalada no MuMu; validação completa de coleta e alertas permanece pendente.

## Terceira entrega — 24/10/2026

- [x] Cancelar ofertas disponíveis e escalas reivindicadas sem exigir veículo cadastrado.
- [x] Liberar o perfil apenas quando ainda aponta para a escala cancelada; preservar uma atribuição posterior.
- [x] Cancelar somente rotas pertencentes à escala, mantendo o histórico e a auditoria.
- [x] Evitar criação ou alteração de reservas semanais para ofertas sem veículo; preservar a liberação correta no modelo administrativo.
- [x] Bloquear cancelamento quando existe acompanhamento operacional não concluído, mesmo pausado ou antigo.
- [x] Exigir cancelamento antes do arquivamento; restaurar ofertas sem torná-las disponíveis automaticamente.
- [x] Retirar a ação de atribuir ao veículo das escalas reivindicadas sem veículo.
- [x] Validar reservas administrativas com sete dias dentro do limite de processamento das regras.
- [x] Publicar e verificar as regras e o Hosting; conferir Arquivo e cancelamentos → Escalas online, sem cancelar registros reais.
- [x] Registrar testes, evidências e limites em [CANCELAMENTO-ESCALAS-2026-10-24.md](CANCELAMENTO-ESCALAS-2026-10-24.md).

Esta entrega altera a administração e as regras; não exige reinstalação dos aplicativos Android. Não conclui notificações em segundo plano nem a reserva da execução anterior ao primeiro GPS.
