# Checklist de evolução do RotaLimpa

Atualizado em 03/10/2026. Projeto e ferramentas no D:.

## 1. Rotas por motorista, data e permissões — em andamento
- [x] Identificar a consulta que expunha rotas de outros motoristas.
- [x] Consultar apenas rotas atribuídas ao e-mail da conta conectada.
- [x] Restringir a lista à semana corrente e selecionar a rota pelo dia da coleta.
- [x] Impedir abertura, pelo app, de rota atribuída a outra conta.
- [x] Impedir início de GPS em rota de outro dia, cancelada ou concluída.
- [x] Preservar rotas antigas sem data, exibindo “Sem data definida”.
- [x] Cobrir seleção, datas, isolamento da lista e ausência de login com testes.
- [x] Instalar no MuMu e conferir a consulta autenticada: retornou apenas a rota de São Brás.
- [x] Conferir visualmente “Minhas Rotas da Semana” no MuMu: somente São Brás, dias e horário variável corretos.
- [x] Inspecionar regras publicadas do Firestore: acesso amplo a qualquer usuário autenticado.
- [ ] Auditar Storage quando o console disponibilizar buckets/regras; hoje pede upgrade do plano.
- [x] Testar negação de leitura/gravação de outra conta nas regras, inclusive alteração de perfil (29 cenários no emulador).
- [x] Publicar regras por perfil no Firestore e validar leitura autenticada de São Brás após publicação.
- [ ] Migrar atribuições para UID do Firebase e definir como administrar datas, turnos e múltiplas rotas por dia.
- [x] Configurar São Brás com calendário recorrente: terça, quinta e sábado; chegada conforme rotas anteriores.
- [ ] Definir e migrar os calendários dos demais motoristas.

O filtro no aplicativo não substitui as regras de autorização do Firebase. A regra anterior foi copiada para docs/firebase/firestore-publicadas-2026-10-03.rules. A auditoria em docs/firebase/AUDITORIA-INICIAL.md identificou acesso amplo entre contas autenticadas. Não publicar regras novas sem conhecer as regras atuais e testar os demais perfis. Rotas antigas continuam disponíveis por compatibilidade; sua data real ainda não está definida.

## 2. Percurso pelas ruas no Android
- [ ] Escolher integração de cálculo de trajeto considerando disponibilidade, custos e credenciais.
- [ ] Respeitar sequência de pontos e sentidos de circulação.
- [ ] Separar falha de cálculo de rota demonstrativa e comunicar ao motorista.
- [ ] Validar São Brás e bairros com percursos distintos.

## 3. Operação sem internet — em andamento
- [x] Persistir posições no Android, inclusive após encerrar o processo e reabrir.
- [x] Sincronizar posições com IDs estáveis, confirmação antes da remoção e isolamento por UID.
- [x] Mostrar posições pendentes, envio em andamento e bloqueio de permissão com linguagem simples.
- [x] Validar posições sem rede, encerramento do processo e reenvio no MuMu com Firebase local.
- [x] Impedir início da gravação de histórico enquanto posições aguardam confirmação (teste automatizado).
- [x] Restaurar geometria, progresso, horário inicial, distância e histórico GPS da coleta após reinício no Android; abrir pausado.
- [x] Salvar pedido de encerramento offline e testar reinício, commit atômico e perda de confirmação no Android.

## 4. Finalização e histórico
- [x] Separar simulação e teste de GPS da gravação de coleta real.
- [x] Impedir finalizar antes de começar e impedir repetição após sucesso.
- [x] Aguardar envio de telemetria em andamento antes da limpeza do veículo ativo.
- [x] Mostrar confirmação apenas após resposta do servidor e registrar conclusão parcial conforme o progresso.
- [x] Pedir confirmação explícita ao usuário antes de encerrar coleta parcial.
- [x] Tornar finalização idempotente no servidor, inclusive após resposta perdida ou reinício; ambos os históricos e retirada do veículo na mesma transação.
- [ ] Atualizar a atribuição da rota e conferir histórico/relatório por usuário.

## 5. Perfil e cadastro
- [x] Diferenciar cadastro público de cidadão e provisionamento administrativo de motorista.
- [ ] Remover “Web” e informações demonstrativas do perfil Android.
- [ ] Mostrar somente informações confirmadas em perfil/configurações.
- [x] Publicar e testar regras de criação e alteração de perfil no Firebase.

## Validações já feitas
- [x] Login antigo de São Brás e exibição da rota, confirmados pelo usuário.
- [x] Simulação com pausa/retomada/encerramento, confirmada pelo usuário.
- [x] GPS virtual com progresso, desvio e pausa/retomada em teste isolado.
- [x] GPS em segundo plano e com tela apagada no MuMu, após correção do serviço Android.
- [ ] GPS em aparelho físico, economia de bateria prolongada e comportamento após encerramento do processo.
## Convenção inicial de datas

O campo opcional dataColeta usa o formato YYYY-MM-DD (por exemplo, 2026-10-03). A semana vai de segunda a domingo. Registros anteriores sem esse campo permanecem acessíveis por compatibilidade e são apresentados como sem data definida. São Brás usa diasSemana [2,4,6] e horarioVariavel true. O turno Manhã já cadastrado foi preservado; a chegada depende das rotas anteriores. Os calendários das demais rotas e múltiplos turnos ainda precisam ser definidos.

Validação automatizada: 105 testes Flutter aprovados (104 na suíte completa e 1 novo teste de tela na execução direcionada) e 32 testes de regras passaram; análise estática limpa. A etapa 1 continua em andamento até migrar a identidade das atribuições para UID e definir o calendário.

Validação integrada em 03/10/2026: a consulta feita pelo aplicativo, usando a conta conectada no MuMu, retornou 1 rota (São Brás), pertencente à conta. A consulta foi somente de leitura; nenhum calendário, perfil ou regra do Firebase foi alterado.

Regras por perfil publicadas em 03/10/2026 às 15:36 (UTC-3). Backup, limites e validação pós-publicação documentados em docs/firebase/VALIDACAO-REGRAS.md.

Etapa offline iniciada: fila SQLite por UID, confirmação de envio em lotes pequenos, reabertura e proteção contra troca de conta. Finalização offline e restauração completa da coleta serão acompanhadas separadamente.

Etapa offline validada em 03/10/2026: duas posições persistidas sem rede, recuperadas após encerramento do processo e confirmadas no Firebase local; 0 pendências e 2 registros remotos. Regras de propriedade dos pings por UID publicadas às 16:15 (UTC-3). Detalhes e limites em docs/OFFLINE-VALIDACAO.md. Recuperação da sessão concluída na etapa seguinte; finalização idempotente permanece pendente.

Após a etapa offline, a versão normal foi reinstalada no MuMu; login e rota São Brás preservados. Consulta autenticada somente de leitura confirmou 1 rota da conta conectada.


Sessão de coleta validada em 03/10/2026 no MuMu: processo encerrado, início e progresso recuperados, GPS pausado, 2 posições anteriores preservadas e 1 nova posição após retomada. Oito novos testes de sessão aprovados. Detalhes em docs/SESSAO-VALIDACAO.md. Finalização idempotente concluída na etapa seguinte; criação de nova operação para a mesma atribuição permanece pendente.

Finalização protegida concluída em 03/10/2026: pedido persistido antes da rede, ID e horário fixos, tentativas após reinício, transação de ambos os históricos e retirada do veículo. MuMu com Firebase local confirmou 1 histórico pessoal, 1 operacional, 0 veículo ativo e 0 posições pendentes após dois reinícios e confirmação local perdida. Regras publicadas às 17:09 (UTC-3). Detalhes em docs/FINALIZACAO-VALIDACAO.md.


## Próxima coleta — 03/10/2026
- [x] Preparar outra operação somente após encerramento confirmado, sem pendências.
- [x] Arquivar snapshot e pontos anteriores por UID e ID da operação, na mesma transação que libera a sessão.
- [x] Zerar somente o progresso da próxima operação; GPS depende de ação separada.
- [x] Confirmar encerramento parcial e permitir cancelar sem encerrar.
- [x] Testar duas operações com IDs distintos, reinício, arquivo de pontos e bloqueio sem confirmação.
- [ ] Definir calendário, turnos e atribuições por UID antes de implantar uma escala real.

A criação de nova operação para a mesma atribuição, citada como pendente no registro anterior, foi concluída. A atribuição ainda precisa estar disponível hoje. Não há mudança nas regras do Firebase nesta etapa.
MuMu atualizado: login e coleta já encerrada de São Brás preservados. Botão de próxima coleta e diálogo conferidos. Nenhuma nova operação real foi preparada durante a validação; cancelamento e confirmação foram testados em cenários isolados.
## Escala semanal e referência de Belém — 03/10/2026
- [x] Publicar somente os dias de São Brás e a indicação de horário variável, com backup prévio.
- [x] Preservar coleta incompleta de outro dia e impedir retomada do GPS como coleta de hoje.
- [x] Arquivar coleta concluída de outro dia somente quando confirmada e sem posições pendentes.
- [x] Preparar validação de propriedade por UID no modelo, mantendo compatibilidade com registros antigos.
- [ ] Migrar consultas, regras e cadastros para UID em conjunto; hoje a consulta e as regras de rotas ainda usam e-mail.
- [x] Importar a referência do chat “Simular rota de coleta em Belém”: Pedreira → Marco → Canudos, oito trechos contínuos, aproximadamente 4,1 km.
- [ ] Calcular e validar a ligação Canudos → São Brás e as restrições operacionais do caminhão.

Detalhes em docs/ESCALA-SEMANAL-VALIDACAO.md. A referência em docs/rotas/belem-pedreira-marco-canudos.geojson é simulada e não foi publicada como rota operacional. As previsões de duração do chat dependem de hipóteses e não definem horário de chegada.

## Escala com vários bairros — 04/10/2026
- [x] Substituir a abertura automática do bairro pela consulta da escala do motorista.
- [x] Mostrar caminhão, turno e bairros como etapas; permitir agrupamento e ordem explícitos.
- [x] Preservar cadastro de São Brás, sessões e históricos por etapa.
- [ ] Separar escalas, veículos e percursos no banco e migrar a atribuição completa para UID.
- [ ] Validar percursos antes de incluir Pedreira, Marco e Canudos na escala operacional.
- [ ] Consolidar progresso e encerramento da escala completa.

Detalhes da primeira implementação e limites em docs/ESCALA-MOTORISTA.md.
Validação desta etapa: 111 testes Flutter aprovados, análise estática limpa, APK instalado e entrada/consulta semanal conferidas no MuMu. Nenhum cadastro ou regra de produção foi alterado nesta etapa.

## Escala e cadastros separados por UID — 04/10/2026
- [x] Separar veículo, percurso e escala no Firebase para São Brás.
- [x] Ativar leitura da escala por UID para a conta existente, sem fallback silencioso.
- [x] Publicar regras de leitura dos catálogos e escalas com propriedade por UID.
- [x] Identificar veículo ativo e novos históricos operacionais por UID.
- [x] Testar compatibilidade, autoatribuição negada, outras contas e mudança de e-mail.
- [x] Instalar no MuMu e validar entrada e consulta semanal depois da migração.
- [ ] Migrar os demais motoristas após confirmar suas escalas.
- [ ] Migrar a chave de veículo ativo para ID estável e consolidar execução diária da escala.
- [ ] Validar e incluir os próximos bairros e a ligação até São Brás.

Validação atual: 116 testes Flutter e 40 testes de regras aprovados; análise estática limpa. Os itens antigos de migração global continuam pendentes para os demais motoristas. Detalhes e recuperação em docs/ESCALA-UID-VALIDACAO.md.

## Acompanhamento local da escala — 04/10/2026
- [x] Mostrar progresso por bairro e contador de atendimentos encerrados no dia.
- [x] Distinguir encerramento parcial de percurso completo e confirmação pendente.
- [x] Separar contas e dias; considerar a operação mais recente por bairro.
- [x] Disponibilizar coletas anteriores pendentes mesmo em dias sem escala.
- [x] Validar leitura SQLite consistente e apresentação em telas pequenas.
- [ ] Consolidar execução entre aparelhos e implementar encerramento da escala completa no servidor.
- [ ] Validar a ligação Canudos → São Brás e os demais percursos antes de ampliar a escala real.

126 testes Flutter aprovados e análise estática limpa. O acompanhamento é local e está identificado como Dados deste aparelho. Detalhes em docs/PROGRESSO-ESCALA-VALIDACAO.md.
MuMu atualizado e conferido: entrada sem escala no domingo e consulta semanal de São Brás preservadas; nenhuma coleta real iniciada ou encerrada.

## Revisão dos percursos de Belém — 04/10/2026
- [x] Conferir continuidade dos oito trechos e sentido dos 78 segmentos na referência OSM.
- [x] Calcular ligação de deslocamento Canudos → início cadastrado de São Brás: aproximadamente 1,4 km, perfil automóvel.
- [x] Gerar GeoJSON de planejamento e desenho leve para revisão.
- [x] Registrar afastamento de aproximadamente 16 m na entrada de São Brás e restrições de conversão para revisão.
- [ ] Obter modelo ou dimensões e peso máximo do Caminhão 05; usuário ainda não dispõe dos dados.
- [ ] Validar conversões, condições em campo, entrada de São Brás e cobertura dos pontos de coleta.
- [ ] Liberar os percursos para caminhão e somente então incluir os bairros na escala real.

Revisão documentada em docs/rotas/AUDITORIA-PERCURSOS-BELEM.md. Planejamento permanece separado da escala ativa; nenhum dado de produção foi alterado.

## Conversões e São Brás — revisão local em 04/10/2026
- [x] Comparar 77 transições da referência com as restrições disponíveis no OSM; sem conflito identificado nesse cadastro.
- [x] Analisar localmente os 13 pontos e as 12 ligações retas atuais de São Brás.
- [x] Identificar cinco ligações com amostras a mais de 30 m da via mais próxima e preparar desenho para revisão.
- [x] Aprovar sete testes das ferramentas locais de auditoria.
- [ ] Recalcular o percurso para seguir as ruas e conferir sua adequação antes de substituir a geometria ativa.
- [ ] Autorizar, se desejado, o envio dos 13 pontos ao roteador público para esse recálculo; consulta bloqueada pela revisão automática e não executada.

Detalhes em docs/rotas/AUDITORIA-PERCURSOS-BELEM.md; desenho em docs/rotas/revisao-saobras.html. Nenhum cadastro de produção, sessão, histórico ou APK foi alterado nesta continuação.

## Proposta pelas ruas de São Brás — 04/10/2026
- [x] Receber autorização explícita para a consulta dos 13 pontos ao OSRM e executar o cálculo.
- [x] Validar resposta com 13 pontos, 12 ligações, 230 coordenadas e distância de aproximadamente 7,62 km.
- [x] Comparar com a geometria atual de aproximadamente 2,16 km; gerar proposta visual e GeoJSON separado.
- [x] Destacar pontos 7 e 11, ajustados em mais de 30 m, e acessos por alamedas/passagens para revisão.
- [ ] Confirmar se os pontos são de coleta real, sua ordem e os acessos corretos para caminhão.
- [ ] Após revisão operacional, preparar uma nova versão do percurso e sua migração sem invalidar coleta em andamento.

A autorização resolveu a pendência anterior de consulta externa. A proposta não foi implantada: escala, sessões e geometria ativa preservadas. Desenho em docs/rotas/proposta-saobras.html.

## Revisão dos acessos da proposta de São Brás — 04/10/2026
- [x] Identificar geometricamente 227 dos 229 segmentos da proposta na cópia OSM.
- [x] Destacar 13 registros de via para revisão, incluindo cinco com access=private.
- [x] Preparar opções locais para conferir os pontos 7 e 11 sem deslocá-los no cadastro.
- [ ] Confirmar com o usuário se os 13 pontos são reais ou de teste.
- [ ] Confirmar atendimento e permissão de acesso aos trechos privados, dois segmentos sem correspondência e adequação ao caminhão.

Relatório: docs/rotas/REVISAO-ACESSOS-SAOBRAS.md. A comparação visual proposta-saobras.html recebeu o diagnóstico. Nenhuma nova consulta externa, alteração de Firebase ou versão do aplicativo nesta etapa.

## Novo circuito de teste — 04/10/2026
- [x] Confirmar que os 13 pontos anteriores eram apenas desenho de teste.
- [x] Criar circuito pelas vias principais: Gentil Bittencourt, Barão de Mamoré, Conselheiro Furtado e José Bonifácio; aproximadamente 1,03 km.
- [x] Evitar acessos privados identificados e conferir sentido/conversões na cópia OSM.
- [x] Validar progressão até 100% no MuMu: 69/69 pontos densificados, sem GPS real ou Firebase.
- [x] Testar pausa, retomada e posição em desvio; 130 testes Flutter aprovados, análise limpa.
- [x] Restaurar aplicativo normal no MuMu preservando login e escala real.
- [ ] Disponibilizar o circuito como opção explícita de teste dentro do aplicativo normal.
- [ ] Definir cobertura real, veículo e condições em campo antes de migração operacional.

Detalhes e limites em docs/rotas/CIRCUITO-TESTE-SAOBRAS.md. Visual: docs/rotas/circuito-teste-saobras.html. A nova geometria não foi publicada em produção.

## Percurso de teste no aplicativo — 04/10/2026
- [x] Adicionar Percurso de teste ao menu do motorista.
- [x] Abrir sem início automático e identificar a posição como simulada.
- [x] Implementar iniciar, pausar, retomar e reiniciar, em memória.
- [x] Pausar em segundo plano, exigir retomada manual e cancelar ao sair da tela.
- [x] Manter o teste sem GPS, repositório, sessão, sincronização ou escrita Firebase.
- [x] Aprovar 135 testes Flutter e análise estática; instalar APK normal atualizado no MuMu.
- [x] Conferir abertura pelo menu e conclusão 69/69, 100%, com conta São Brás preservada.

A pendência anterior de disponibilizar o circuito no aplicativo foi concluída. Detalhes em docs/TESTE-NO-APP-VALIDACAO.md. A escala real e os históricos permanecem preservados; cobertura real e veículo ainda precisam de definição.

## Cidadão: município completo — 04/10/2026
- [x] Adicionar Ver mapa de Belém ao painel Minha Coleta.
- [x] Incluir malha oficial simplificada do IBGE: território municipal, distritos e ilhas.
- [x] Enquadrar toda a extensão, restringir centro da câmera e zoom, destacar contorno e oferecer reenquadramento.
- [x] Explicar áreas vizinhas nas bordas e separar limite geográfico de cobertura de coleta.
- [x] Validar erro/retentativa, geometria, câmera e acesso pelo painel: 141 testes Flutter aprovados, análise limpa.
- [x] Conferir o mapa renderizado no MuMu e preparar APK normal atualizado preservando a conta.
- [ ] Substituir informações demonstrativas de horário, caminhão ativo e notificações por estados reais do cidadão.
- [ ] Vincular endereço/região a calendário e escala antes de mostrar previsão de chegada ou caminhão.

Detalhes em docs/MAPA-CIDADAO-VALIDACAO.md. Nenhuma conta ou dado de produção foi alterado nesta etapa.
APK normal final instalado e acesso real conferido pela conta de cidadão conectada: Minha Coleta → Ver mapa de Belém. Nenhum login ou perfil alterado pela implementação.

## Separação em três produtos — 05/10/2026

- [x] Reaproveitar um único projeto e serviços compartilhados.
- [x] Criar entradas para caminhão, cidadão e administração.
- [x] Restringir telas por produto e cadastro público ao cidadão.
- [x] Exigir claim administrativa para consultar os catálogos.
- [x] Preservar a entrada atual e os dados do aplicativo instalado.
- [x] Registrar identificadores Android próprios para instalação simultânea.
- [ ] Validar administração com uma conta autorizada, sem conceder acesso pelo perfil.
- [ ] Implementar edição administrativa com validações.
- [ ] Conectar indicadores do cidadão a dados reais.

Detalhes: `docs/SEPARACAO-PRODUTOS.md`.
- [x] Validar 144 testes e análise sem avisos.
- [x] Compilar as duas entradas Android e a administração web.
- [x] Conferir as telas de login das novas entradas no MuMu e instalar os dois pacotes lado a lado.


## Integração Android independente — 05/10/2026

- [x] Registrar Caminhão e Cidadão no Firebase existente.
- [x] Configurar nomes, pacotes e arquivos Firebase por variante.
- [x] Preservar pacote original como variante padrão legacy.
- [x] Validar coexistência das três instalações no MuMu.
- [x] Adaptar a identificação e os exemplos de e-mail do login por produto.
- [x] Criar atalho para iniciar ou compilar cada produto.
- [ ] Conferir login real e mapas em cada pacote novo.
- [ ] Definir assinatura de produção e conferir restrições das chaves de mapas.

Detalhes: `docs/IDENTIDADES-ANDROID.md`.

## Cidadão autenticado e painel revisado — 05/10/2026

- [x] Validar login existente no pacote independente do cidadão.
- [x] Validar Google Maps com todo o município, distritos e ilhas.
- [x] Substituir horário e caminhão fictícios por estados de indisponibilidade.
- [x] Desativar alertas até implementação de notificações reais.
- [x] Separar cronograma público da consulta privada do motorista.
- [x] Manter o menu do cidadão mesmo se o perfil não carregar.
- [ ] Publicar cronograma real por bairro pela administração.
- [ ] Integrar acompanhamento e alertas reais do caminhão.
- [ ] Validar login e mapa no novo pacote do caminhão com conta de motorista.

Detalhes: `docs/CIDADAO-PAINEL-VALIDACAO.md`.

## Publicação de cronogramas — 05/10/2026

- [x] Implementar cadastro administrativo de cronogramas com validações.
- [x] Implementar rascunho, publicação e retirada de publicação.
- [x] Conectar o cronograma do cidadão à coleção de informações públicas.
- [x] Preparar regras que restringem escrita à administração e leitura do cidadão às publicações.
- [x] Aprovar 153 testes Flutter, 42 testes de segurança e análise sem avisos.
- [x] Compilar administração web e atualização do cidadão.
- [ ] Concluir cadastro e autorização confiável da conta administrativa.
- [ ] Publicar regras em produção após comparação com as regras atuais.
- [ ] Validar publicação real pelo painel e consulta no cidadão.
- [ ] Instalar a atualização do cidadão após ativação das regras.

Detalhes e estado de ativação: `docs/CRONOGRAMA-PUBLICO.md`. Nenhum cronograma ou nova regra foi publicado em produção nesta etapa.
- [x] Confirmar cadastro da conta administrativa indicada.
- [x] Conceder claim admin=true após autorização explícita e confirmar pelo Firebase Admin SDK no Cloud Shell.
- [ ] Validar login dessa conta na plataforma administrativa.

A autorização administrativa foi concluída. A publicação das regras de cronograma e a instalação da atualização do cidadão ainda aguardam a ativação e validação em produção.
## Cronograma ativado no cidadão — 05/10/2026

- [x] Comparar e preservar cópia das regras anteriores de produção.
- [x] Publicar regras da coleção de cronogramas, preservando proteção operacional.
- [x] Publicar São Brás: terça, quinta e sábado, horário variável.
- [x] Instalar atualização do cidadão preservando sessão e dados.
- [x] Confirmar leitura real do cronograma publicado no MuMu.
- [ ] Validar login administrativo e ações de publicação pela interface.
- [ ] Vincular bairro/região do cidadão ao resumo Minha Coleta.
- [ ] Integrar acompanhamento e alertas reais.

Estado atual e evidências em docs/CRONOGRAMA-PUBLICO.md. Esta seção conclui as pendências anteriores de regras, instalação e consulta real do cronograma; validação de edição pelo painel permanece pendente.
## Painel administrativo validado — 05/10/2026

- [x] Validar login da conta administrativa e consulta aos catálogos.
- [x] Rejeitar formulário de cronograma incompleto.
- [x] Criar rascunho pela interface e confirmar ausência no cidadão.
- [x] Publicar pela interface e confirmar atualização automática no cidadão.
- [x] Retirar publicação e confirmar remoção automática da lista pública.
- [x] Preservar São Brás e deixar o teste apenas em rascunho identificado.
- [ ] Vincular bairro/região ao resumo Minha Coleta.

Validação de administração e cronograma concluída; evidências e estado final em docs/CRONOGRAMA-PUBLICO.md.
## Bairro acompanhado no cidadão — 05/10/2026

- [x] Conectar resumo Minha Coleta aos cronogramas publicados.
- [x] Permitir escolha de bairro publicado e guardar preferência privada por conta.
- [x] Preservar escolha quando cronograma é retirado e distinguir falhas de consulta.
- [x] Validar 156 testes Flutter, análise limpa e 43 testes de regras.
- [x] Ativar regras privadas e instalar atualização preservando login.
- [x] Conferir painel com convite de seleção no MuMu.
- [ ] Confirmar bairro escolhido pelo usuário e conferir gravação e recuperação real.

Detalhes e limites em docs/CIDADAO-BAIRRO-VALIDACAO.md. A escolha abrange os bairros com cronograma já publicado; não representa cobertura integral da coleta no município.
## Endereço automático e preparação do CPF — 05/10/2026

Esta seção atualiza o estado das pendências anteriores de vínculo do bairro. A escolha manual passa a ser alternativa para perfis sem endereço válido, e sua validação real por escolha do usuário não bloqueia a programação pelo cadastro.

- [x] Usar automaticamente o bairro registrado em endereço de Belém/PA.
- [x] Preservar seleção manual para cadastros incompletos e preferência privada existente.
- [x] Normalizar comparação de bairros sem alterar o cadastro.
- [x] Informar ausência de publicação para o bairro correspondente.
- [x] Aprovar análise Flutter, 161 testes Flutter e seis testes do serviço CPF.
- [x] Recompilar e instalar cidadão preservando sessão e dados.
- [x] Confirmar Canudos automaticamente no MuMu, sem seleção repetida.
- [x] Preparar cliente e serviço seguro para CPF com a senha existente.
- [ ] Ativar login CPF: adiado por escolha do usuário de manter o projeto gratuito.
- [ ] Publicar programação validada para Canudos e outros bairros conforme dados reais disponíveis.
- [ ] Implementar alertas por trecho e avanço no percurso, sem disparo apenas por raio.
- [ ] Integrar mapa de acompanhamento após alerta real.

Detalhes: docs/CIDADAO-BAIRRO-VALIDACAO.md e docs/LOGIN-CPF-PREPARACAO.md. CPF não aparece como opção no aplicativo distribuído; e-mail e senha continuam disponíveis. Sem mudanças em faturamento ou regras nesta etapa.

## Regra de aproximação por rua — 05/10/2026

- [x] Implementar avaliação local por passagem de rua e revisão, sem usar apenas raio.
- [x] Medir distância restante pelo traçado e exigir avanço confirmado.
- [x] Rejeitar GPS antigo/impreciso, rua diferente, geometria ambígua e caminhão que já passou.
- [x] Preparar supressão de duplicados em memória por sessão e passagem.
- [x] Aprovar nove testes de cenários de aproximação.
- [ ] Associar localização real do cidadão à passagem de coleta confirmada.
- [ ] Disponibilizar acompanhamento mínimo seguro para o cidadão e validar regras.
- [ ] Persistir avisos por conta/sessão e integrar notificações e mapa após alerta.
- [ ] Validar entrega com aplicativo fechado e testes em campo.

A regra de decisão está preparada, mas alertas reais e mapa de acompanhamento ainda não foram ativados. Detalhes, parâmetros e limites: docs/CIDADAO-PROXIMIDADE-POR-TRECHO.md.

- [x] Confirmar análise sem avisos e os 170 testes completos do aplicativo.

## Canal mínimo de acompanhamento — 05/10/2026

- [x] Definir contrato público estrito sem dados pessoais ou vínculos operacionais.
- [x] Preparar regras locais de autorização administrativa e envio somente pelo motorista atribuído.
- [x] Validar 51 testes Firestore no emulador, preservando os cenários anteriores.
- [x] Preparar publicador separado, com precisão e observação recente obrigatórias.
- [x] Conectar amostras públicas à regra de aproximação e reiniciar comparação ao trocar sessão/passagem.
- [x] Testar descarte de cache/escrita pendente, expiração sem novos dados, erro e cancelamento.
- [ ] Cadastrar e confirmar passagens/geometria, sessão e autorização da coleta de teste.
- [ ] Integrar publicador ao GPS e fornecer ID público correto ao cidadão.
- [ ] Confirmar localização do cidadão na rua atendida.
- [ ] Comparar e publicar regras em produção; validar acompanhamento de teste ponta a ponta.
- [ ] Ativar avisos reais, mapa após alerta e persistência por conta/sessão.

Detalhes: docs/CIDADAO-CANAL-ACOMPANHAMENTO.md. Canal ainda não ativado na interface; não houve publicação de dados, mudança de faturamento ou alteração das regras de produção.

- [x] Verificação final: análise Flutter sem avisos e 180 testes completos aprovados.

## GPS associado à rua e simulação visível — 05/10/2026

- [x] Extrair quatro passagens do circuito salvo e 113 segmentos de vias de referência.
- [x] Implementar associação de TelemetryPoint com precisão, cobertura e identidade da rua.
- [x] Bloquear rua paralela próxima, cruzamentos e múltiplas passagens sem confirmação.
- [x] Ligar posição simulada ao publicador, contrato público, consumidor e aviso em memória.
- [x] Exibir mapa esquemático somente após aviso válido e retirar acompanhamento em pausa/término.
- [x] Disponibilizar teste identificado no painel do cidadão em compilação de desenvolvimento.
- [x] Aprovar sete novos testes da associação, adaptador, demonstração e tela.
- [x] Análise sem avisos, 187 testes, APK instalado e aviso/mapa conferidos no MuMu.
- [ ] Homologar catálogo/trechos para operação e confirmar ponto de atendimento do cidadão.
- [ ] Conectar GPS real e publicar canal aprovado de coleta de teste após comparação de regras.
- [ ] Integrar notificações reais, persistência e entrega em segundo plano.

Detalhes: docs/CIDADAO-SIMULACAO-AVISO-MAPA.md. Demonstração inteiramente local; sem localização real ou escrita no Firebase.

## Administração de escalas e revisão de percursos — 05/10/2026

- [x] Reaproveitar leitura de escala por UID, caminhão e percursos já utilizada pelo motorista.
- [x] Criar formulário administrativo com motorista, veículo ativo, dias, turno e sequência de bairros.
- [x] Salvar rascunho sem alterar atribuição atual.
- [x] Preparar ativação transacional com bloqueio de veículo ocupado e percursos sem liberação.
- [x] Adicionar revisão visual de percurso com confirmação humana e verificação de alteração concorrente.
- [x] Aprovar oito testes específicos de transações, formulário e revisão.
- [x] Análise limpa, 195 testes, web compilada e rascunho salvo pela interface real, com escala ativa preservada.
- [ ] Validar ativação adequada e recebimento no equipamento do caminhão.
- [ ] Implementar cadastro/edição de geometria pelo mapa e gestão completa da frota.
- [ ] Configurar distribuição interna e equipamentos do aplicativo do caminhão.

Detalhes: docs/ADMIN-ESCALAS-PERCURSOS.md. Rascunhos e revisão são separados da ativação; não houve substituição da escala atual ou homologação automática de percurso.

- [x] Conferência no app interno instalado: atualização da atribuição existente, calendário São Brás terça/quinta/sábado e ausência correta de coleta na segunda-feira (05/10/2026).
- [ ] Validar a substituição pela nova escala administrativa no equipamento; o rascunho não foi ativado nesta conferência.

- [x] Corrigir conflito do Caminhão 05 entre duas contas: São Brás mantida, reserva conferida no Firebase, escala de Daniel cancelada e escala semanal atualizada no equipamento.
- [x] Identificar contas por e-mail nos seletores e adicionar correção transacional de reserva com bloqueio de coleta em andamento (10 testes específicos aprovados).

## Editor de mapa e teste com celular (05/10/2026)
- [x] Desenhar percurso em mapa real, desfazer pontos e salvar sem alterar escala atual.
- [x] Catálogo manual de ruas vizinhas e bloqueio de posição ambígua para o teste.
- [x] Simulador administrativo para conta participante e tela de GPS real no APK, habilitada somente na compilação de teste.
- [x] Notificação local Android conferida no MuMu; sem coletar GPS do morador no servidor.
- [x] 201 testes Flutter, análise limpa e 54 testes de segurança.
- [x] Publicar somente o novo canal de teste preservando as regras atuais; confirmação da versão ff7649f7-85f8-4781-b0a5-e9e12758bcde em 05/10/2026.
- [ ] Conferir comunicação ponta a ponta com percurso conferido e testar no celular físico do usuário.


## Administração Urbana Inteligente — 07/10/2026
- [x] Analisar o ZIP e preservar suas fontes úteis no disco D, sem copiar node_modules nem executar o servidor alternativo.
- [x] Reaproveitar identidade visual, menu lateral, painel, mapa, cartões, perfil e temas claro/escuro.
- [x] Integrar indicadores e alertas às coleções reais do Firebase, distinguindo cache e falhas de consulta.
- [x] Preservar autenticação administrativa, escalas, percursos, cronogramas e teste de proximidade.
- [x] Acrescentar busca de motoristas/veículos e cadastro/edição de metadados de veículos sem alterar suas atribuições.
- [x] Análise limpa; 208 testes de domínio e fluxos existentes mais dois testes da interface responsiva aprovados.
- [x] Compilar a administração atualizada para web.
- [ ] Conferir visualmente a plataforma autenticada no navegador do usuário.
- [ ] Gestão segura de contas de motoristas, homologação do caminhão e distribuição interna continuam em etapas próprias.

Detalhes: docs/INTEGRACAO-URBANA-INTELIGENTE.md.

## Gestão administrativa protegida — 07/10/2026
- [x] Escolha confirmada pelo usuário: senha da conta administrativa, sem chave separada nem alteração de plano.
- [x] Preparar confirmação por reautenticação para publicação, atribuição, liberação, cancelamento, arquivamento, restauração e criação de motorista.
- [x] Editar cronogramas e rascunhos; preparar novas versões sem substituir a coleta ativa.
- [x] Preparar contas internas de motorista e editar dados sem trocar a identidade de contas existentes.
- [x] Arquivar/restaurar preservando histórico e bloqueando registros em uso.
- [x] Auditoria transacional das alterações operacionais sensíveis, sem senhas ou cópias de dados pessoais.
- [x] Regras candidatas verificadas: 54 testes de regressão e 10 específicos de segurança.
- [x] Bloquear os controles sensíveis enquanto a proteção não estiver publicada.
- [x] Publicar somente a proteção administrativa sobre as regras reais; versão ativa 1aa5d4c5-841f-49b2-824b-9221708f2229 e marcador de ativação confirmados em 07/10/2026.
- [ ] Conferir criação de motorista e confirmação por senha na plataforma autenticada.
- [ ] Instalar e validar o APK interno atualizado no equipamento.

Detalhes: docs/GESTAO-ADMINISTRATIVA-SEGURA.md.
- [x] Compilar APK interno atualizado (57,2 MB) e preservar sessão/instalação existente no equipamento.
- [x] Autorização do usuário para publicar a proteção administrativa recebida.
- [x] Permissão Google do Cloud Shell concedida pelo usuário; publicação administrativa concluída.


## Padronização visual — 08/10/2026

- [x] Tema compartilhado entre cidadão, caminhão e administração: verde operacional, azul escuro, campos, cartões, botões e mensagens.
- [x] Tema claro/escuro administrativo utiliza a mesma base visual.
- [x] Ações com área mínima de toque de 48 pixels e contraste das ações principais verificado.
- [x] Cadastros administrativos distribuem ações abaixo dos dados em telas estreitas.
- [x] Cartões do motorista e cidadão alinhados ao padrão compartilhado.
- [x] 217 testes existentes e 2 testes de contraste/texto ampliado passaram.
- [ ] Conferir visualmente a versão atualizada no navegador e nos dispositivos.
- [x] Plataforma web gerada e servidor local iniciado.
- [x] APKs atualizados: cidadão com teste de proximidade (57,4 MB) e caminhão interno (57,3 MB); arquivos na pasta de entregas.


## Percursos pelas ruas e acompanhamento em etapas — início

- [x] Editor com pontos identificados e arrastáveis, percurso laranja e ruas vizinhas distintas.
- [x] Cálculo OSRM de 2 a 25 pontos após autorização do usuário e confirmação na tela, com opção de desfazer.
- [x] Teste controlado: avisos de início, aproximação e quase chegada deduplicados por sessão.
- [x] Mapa aberto por botão na aproximação: caminhão verde, morador azul e linha laranja.
- [x] Passagem confirmada em duas amostras e com margem para incerteza GPS; encerramento do acompanhamento na mesma sessão.
- [ ] Separar trechos de coleta e deslocamento no cadastro operacional.
- [ ] Vincular endereço/ponto do morador à passagem dirigida e confiável.
- [ ] Integrar o painel principal com acompanhamento público da operação real.
- [ ] Validar e publicar a proteção do fluxo operacional antes de ativá-lo.
- [ ] Notificações com aplicativo fechado e deduplicação persistente.

Detalhes em docs/EVOLUCAO-PERCURSOS-E-ACOMPANHAMENTO.md.
- [x] Plataforma compilada e disponível no servidor local 8090.
- [x] APK de teste atualizado e instalado sobre a versão existente no MuMu; compilação Android concluída.
- [x] Regressão: 223 testes passaram; validação dirigida final: 16 testes passaram, incluindo cálculo simulado e margem de passagem.
- [ ] Executar ensaio completo com um percurso revisado, código de participante e GPS do morador.
- [x] Ensaio integrado automatizado: geometria, associação de rua, feed, quatro etapas em ordem, rua paralela e expiração de posição; dois testes passaram.
- [x] Código de teste recebido e conectado no MuMu; ensaio adiado pelo usuário devido à precisão zero informada pelo GPS virtual.


## Ponto fixo de coleta do morador — 08/10/2026

- [x] Acesso em Minha Coleta e no menu do cidadão.
- [x] Mapa com seleção por toque, marcador arrastável e GPS auxiliar opcional.
- [x] Orientação para marcar junto à entrada do imóvel na rua; confirmação obrigatória após cada ajuste.
- [x] Limite de Belém, incluindo distritos e ilhas; preservação de CEP, bairro e cronograma.
- [x] Salvamento privado no endereço da própria conta; associação ao percurso marcada como pendente.
- [x] Análise Flutter sem apontamentos e 22 testes dirigidos passaram.
- [ ] Validar seleção, salvamento e reabertura no aparelho com um ponto confirmado pelo morador.
- [ ] Associar o ponto a trecho/sentido de coleta e integrar os alertas operacionais.

Detalhes em docs/PONTO-DE-COLETA-DO-MORADOR.md.

- [x] APK do cidadão compilado (60,2 MB) e instalado no MuMu preservando a conta.
- [x] Tela aberta no MuMu: mapa real carregado, endereço do cadastro exibido, confirmação e salvamento desabilitados até selecionar um ponto. Nenhum ponto foi salvo na conta durante essa conferência.


## Terminais e linhas — primeira etapa

- [x] Estrutura de terminal com código fixo e ID.
- [x] Linha vinculada a terminal com sequência de percursos reutilizados.
- [x] Seção administrativa preparada, com confirmação de senha e auditoria.
- [x] Preservação dos cadastros e escalas existentes; sem migração automática.
- [x] Publicação limitada preparada a partir da fonte de regras vigente, sem publicar o rascunho local inteiro.
- [x] 23 testes Flutter dirigidos passaram; análise dos arquivos alterados sem apontamentos.
- [x] Publicação autorizada e concluída no Firebase; regras e marcador de ativação verificados.
- [ ] Informar o primeiro terminal e revisar o vínculo dos cadastros atuais.
- [ ] Isolar contas administrativas e consultas por terminal nas regras do servidor.
- [ ] Reservar motorista, caminhão e linha por período, com proteção transacional contra concorrência.
- [ ] Adaptar o GPSColetaRL para várias escalas compatíveis antes de ativar essa modalidade.

Detalhes em docs/TERMINAIS-LINHAS-E-ESCALAS.md.

- [x] Firebase local: 18 testes de permissões passaram, incluindo oito novos casos de terminais/linhas e dez verificações da proteção administrativa existente.

- [x] Plataforma administrativa compilada com Terminais e linhas e servida na porta 8090. Cadastro permanece pendente de publicação do módulo protegido.

- [x] Terminais e linhas habilitado em produção: ruleset 6919f53a-cb22-4005-8162-5bd83cc9c4a3, marcador configuracao_administrativa/terminais versão 1.

### Atribuição por terminal e linha — preparação local

- [x] Terminal escolhido pelo usuário: TERMINAL-01.
- [x] Formulário de escala com terminal/linha e sequência reaproveitada.
- [x] Conferir terminal do motorista/caminhão e sequência antes de salvar/ativar.
- [x] Reservas globais transacionais de motorista/caminhão/linha por dia e turno.
- [x] Cancelamento libera somente horários da própria escala.
- [x] Patch de regras limitado e dez testes locais de autorização.
- [x] Publicar e verificar regras de reservas no Firebase (08/10/2026).
- [x] Conferir TERMINAL-01 e vínculo São Brás/Caminhão 05 em produção (08/10/2026).
- [ ] Isolar todos os cadastros para logins de terminal.
- [ ] Habilitar múltiplas escalas compatíveis no GPS e nas regras.


### LINHA-01 — simulação controlada

- [x] Rascunho escala_terminal01_linha01_caminhao05_tqs criado e verificado; escala atual preservada.
- [x] Escolha do usuário: manter Pedreira/Guama como teste, sem liberar para operação.
- [x] Acesso Simular percurso de teste em Terminais e linhas, reaproveitando o percurso salvo.
- [ ] Executar simulação com o APK conectado e conferir os três avisos e a passagem pelo ponto.

- [x] Corrigir referência do teste de proximidade para o ponto de coleta salvo; fallback GPS quando ausente. APK atualizado no MuMu em 08/10/2026.
- [ ] Confirmar os avisos Android após reiniciar a simulação com essa versão.

### Limpeza funcional e navegação — 08/10/2026

- [x] Teste validado concentrado no menu do cidadão, preservando configuração de APK de teste.
- [x] Retirar chave de notificações sem ação e acessos duplicados no painel do cidadão.
- [x] Cadastro de motorista concentrado na seção Motoristas.
- [x] Arquivamento/restauração/cancelamento concentrados em menu administrativo próprio, mantendo confirmação por senha.
- [x] Retirar garagem e homologação fixas do perfil compartilhado.
- [x] Dezessete testes de navegação aprovados com teste de proximidade habilitado.

Detalhes em docs/ORGANIZACAO-FUNCIONAL.md. Nenhum cadastro ou histórico excluído.

## Planejamento diário da frota por bairros — 10/10/2026

- [x] Checklist completo de cobertura, distribuição, refinamento, publicação de escalas e integração dos aplicativos.
- [x] Primeira distribuição de cobertura para 1 a 6 caminhões, sem duplicação de coleta.
- [x] Separação de coleta e deslocamento, com cores e distâncias por veículo.
- [x] Rascunhos individuais por veículo e etapa, mantendo revisão antes de salvar.
- [ ] Validar propostas reais de dois e três caminhões com revisão operacional.
- [ ] Refinar equilíbrio por tempo, capacidade, terminal e descarregamento.
- [x] Comparar três estratégias de divisão e escolher pelo maior percurso completo, incluindo deslocamentos/retorno, com desempate pela distância total.
- [x] Oferecer prioridade alternativa de menor distância total, mostrando comparação com a divisão inicial.
- [ ] Integrar plano diário, reservas, publicação protegida e entrega aos aplicativos.

Checklist detalhado e limites: docs/PLANEJAMENTO-DA-FROTA.md. Nesta etapa não há publicação automática de escalas nem mudanças nos cadastros existentes.
## Rascunhos do planejamento da frota — 10/10/2026

- [x] Implementar salvamento integral e lista de planos por setores/etapas.
- [x] Preservar coleta/deslocamento e rejeitar cobertura incompleta, duplicada ou descontínua.
- [x] Exigir confirmação administrativa e preparar regras exclusivas da administração.
- [x] Validar 37 testes de geração/preservação e 6 testes de segurança no emulador.
- [ ] Publicar o bloco de regras de planos da frota; publicação autorizada pelo usuário, mas preferência salva do navegador ainda bloqueia o Cloud Shell.
- [ ] Conferir salvamento/reabertura real após publicação.
- [ ] Integrar terminal, data e recursos cadastrados às versões revisadas do plano.

