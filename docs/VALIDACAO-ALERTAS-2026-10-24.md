# Validação dos alertas — 24/10/2026

## Correções e verificações

- Os sete cenários legados do canal público foram migrados para o contrato
  vigente: ponto salvo e aprovado, escala ativa, vigência, dias, permissões por
  morador, passagem autorizada e sessão identificada pelo percurso.
- A suíte geral passou a 58/58 cenários, incluindo quatro verificações novas do
  ciclo de vida do evento público. A execução combinada com reservas, atribuições
  e execução diária aprovou 102/102 testes contra a fonte completa das regras.
- O publicador de início/pausa/retomada/encerramento usa transações e confere a
  sessão. Uma pausa atrasada não altera a sessão seguinte; retomar conserva o
  início original. Repetir o início não prorroga artificialmente a execução.
- O encerramento público é enviado depois da confirmação do histórico operacional.
  Fechar o mapa posteriormente não converte uma conclusão em pausa.
- As regras impedem reabrir um evento concluído na mesma sessão. Trocar de sessão
  exige um início novo com horário do servidor. O motorista atribuído pode ler
  apenas o evento da linha aprovada para sua escala, inclusive sua ausência antes
  do primeiro início; outros motoristas e consultas gerais continuam bloqueados.
- O morador deixa de ver o mapa quando há conclusão correspondente. Encerrar a
  linha não afirma que o caminhão passou pelo ponto; isso continua exigindo as
  duas amostras de passagem. Uma sessão nova não herda o estado “já passou”.
- O dia operacional usa Belém (UTC−3): um evento de ontem não anuncia coleta hoje.
  GPS válido de sessão estritamente mais nova pode anteceder um evento de início
  atrasado; amostras de sessão anterior ou de outro percurso são rejeitadas.
- Uma consulta tardia de configuração não substitui o percurso após uma troca de
  tela. Tentativa de publicar início que falhou não é tratada como confirmação.

## Resultado automatizado

- 376 testes Flutter aprovados; análise estática sem problemas.
- 102 testes de regras aprovados, sem exclusões dos cenários antigos.
- Fluxo automatizado de GPS → associação à rua → contrato público → avaliação
  do morador → etapas: início, aproximação, preparação e passagem, sem repetição.
  Rua vizinha e simples encerramento não viram confirmação de coleta.
- O executável de segurança foi atualizado para usar as regras correntes em
  todas as cinco suítes principais, isolar os dados e fixar o idioma do emulador.

Logs: `build/alert-audit-flutter-tests.log`, `build/alert-audit-security.log`,
`build/alert-audit-analyze.log` e `build/alert-audit-flow-tests.log`.

## Publicação e aparelhos

Regras publicadas e verificadas: `391856c7-02f2-447d-a892-535f0a9d2822`.
SHA256 da fonte: `2fcbb38cc7f526f4c48c3d63a8f811fee4c121d413f9b2e4602173072d867cb4`.
Backup e recibo: `build/alert-audit-live-before.json` e
`build/alert-audit-publication.json`. A publicação conferiu a base ativa antes da
substituição. Nenhum cadastro operacional foi alterado.

Os APKs Rota Limpa e GPSColetaRT foram compilados e instalados como versão 1.2.1, código 5.
A permissão Android POST_NOTIFICATIONS do Rota Limpa estava desativada no MuMu;
foi habilitada e conferida novamente após atualizar os dois pacotes. Dados e
atribuições existentes foram preservados. Os hashes finais estão em
`build/alert-audit-apk-hashes.json`.

## Pré-verificação dos cadastros (somente leitura)

Para o morador informado na conversa, foram confirmados ponto salvo correspondente
ao vínculo, autorização vigente, calendário consistente para sábado, escala ativa,
percurso incluído e motorista vinculado. Há um atendimento aprovado nessa consulta.

O aplicativo do motorista estava conectado como **Dux**, mas a escala aprovada
está atribuída a **Eduardo Castro**. Isso explica a ausência dessa escala na conta
aberta no MuMu. O usuário escolheu manter Eduardo Castro e a atribuição existente;
não houve troca automática de motorista, escala ou credencial.

Evidência resumida, sem coordenadas nem senhas: `build/alert-audit-readiness.json`.

## Validação no aparelho ainda pendente

1. Concluído pelo usuário e conferido na tela: entrada no GPSColetaRT como Eduardo
   Castro. Escala de 24/10/2026, veículo 01, turno Noite, Canudos/São Brás, ainda
   não iniciada.
2. Conferir a escala e o percurso antes de iniciar; manter o ponto salvo correto
   e o Rota Limpa aberto para os avisos desta versão.
3. Validar posição GPS, precisão, rua/lado e avanço pelo percurso; observar os
   avisos, a liberação do mapa, a retirada após passagem e o envio do feedback.
4. Confirmar o encerramento e a ausência de repetição após reconexão.

A geometria do cadastro real foi conferida com o mesmo associador usado pelo
aplicativo: configuração válida para hoje, passagem existente, rua correspondente
e lado atendido. Resultado sem coordenadas: `build/alert-audit-point-validation.json`.
O arquivo temporário com o ponto e a configuração foi removido após a verificação.

Ao abrir apenas a visualização do percurso, o Android solicitou localização exata
ou aproximada. O usuário concedeu a autorização; a leitura posterior confirmou
ACCESS_FINE_LOCATION e ACCESS_COARSE_LOCATION concedidas. A tela mostrou o mapa
em São Brás, junto à R. Dr. Américo Santa Rosa, com indicação de veículo dentro
da rota, orientação parada e progresso 0%. Essa prévia não comprova atualização
contínua nem entrega de avisos. Não foi acionado o início do percurso.
A escolha entre simulação identificada no MuMu e trajeto real no turno Noite
foi apresentada ao usuário antes de prosseguir com a execução.

Não foi iniciada coleta nem enviada posição operacional para simular sucesso.
Os APKs normais continuam rejeitando posições marcadas como Fake GPS. Uma
simulação no emulador exige um fluxo de validação separado e identificado; ela
não deve gerar registros operacionais ou avisos apresentados como coleta real.

Os testes automatizados validam decisões e permissões, mas não comprovam entrega
de notificações pelo Android durante um trajeto real. O evento público de
encerramento continua dependendo da rede e da autorização vigente; falha nesse
envio não invalida um histórico operacional já confirmado. Uma fila persistente
de retentativa desse evento permanece como melhoria. Avisos com o aplicativo
fechado/FCM continuam pendentes de infraestrutura e avaliação de custos.

## Simulação local escolhida pelo usuário

O usuário escolheu simulação controlada no MuMu, identificada como teste. Foi
preparado o alvo `tool/alert_device_validation.dart`, no pacote legado separado
`com.example.coleta_gps` (nome visível: Rota Limpa • Validação). Ele não substitui
os pacotes do morador ou motorista e não usa seus cadastros, GPS ou escala.

A fixture usa coordenadas fictícias e percorre o associador de ruas, avanço
ordenado, serialização pública, duas amostras de aproximação e CollectionJourney.
O desenho é um esquema local, sem consultar mapas externos. O quarto estágio
retira o desenho e oferece as três respostas de feedback somente em memória.

O canal Android de simulação recebeu texto próprio para `passed` e IDs separados
para os quatro avisos, evitando que o último substitua todos os anteriores. O
canal operacional e sua deduplicação permanecem separados. Os três testes
direcionados (fixture e fluxo público) passaram, e a análise estática completa
terminou sem problemas.

### Resultado no MuMu

Em 24/10/2026, entre 14h15 e 14h16 (Belém/UTC−3), o aplicativo separado foi
instalado e executado. Os quatro estágios produziram confirmação positiva do
Android. A central nativa também continha os quatro títulos com prefixo
`[SIMULAÇÃO]`: início, aproximação, quase chegando e passagem. O log confirmou
acompanhamento indisponível no início, disponível em aproximação/quase chegando
e retirado após passagem. A tela final ofereceu as três respostas e o toque em
“Foi coletado” confirmou resposta apenas local. Não houve escrita no Firebase.

Evidências: `build/alert-device-result.log`,
`build/alert-device-notifications.json`, `build/alert-device-tests.log` e
`build/alert-device-analyze.log`. APK: `app-legacy-release.apk`, SHA256
`F4FCF3FC03DF9C5C34F53808866A9CB88B5C92EFE4F124EB321721FFA53BF8A4`.
Os pacotes de produção permaneceram instalados na versão 1.2.1, código 5.

Este teste local não comprova sincronização entre os aplicativos pelo Firebase,
entrega no canal operacional ou notificações com o aplicativo fechado. A gravação
real do feedback também continua dependendo da validação integrada. O desenho
local é esquemático; sua exibição no estágio de aproximação foi verificada pela
regra e pelo estado registrado, sem captura intermediária da abertura manual.

## Contrato Firebase no dispositivo, isolado da produção

O alvo `tool/alert_firebase_device_validation.dart` usa dois FirebaseApps nomeados,
com autenticações fictícias distintas, no projeto `demo-rotalimpa-device`.
Firestore e Auth são obrigatoriamente dirigidos a localhost (portas 8085/9099,
encaminhadas ao MuMu); há verificação do projeto e do endereço. Não utiliza
instâncias Firebase padrão, tokens ou cadastros reais. Configuração em
`firebase.device-validation.json`; dados sintéticos preparados por
`tool/seed_alert_device_emulator.cjs`, que força os dois destinos locais.

O teste exercita OperationalGpsBridge, CollectionExecutionPublisher,
ApprovedCollectionPublisher, PublicCollectionFeed, PublicCollectionExecutionFeed,
CitizenApproachSession, CollectionJourney e CollectionFeedbackRepository,
com a fonte completa das regras atuais. As coordenadas fictícias entram como
amostras no projeto demo; não se altera a política de Fake GPS dos APKs normais.
O canal nativo operacional será exercitado no pacote separado, com títulos
explicitamente prefixados como SIMULAÇÃO. Esta etapa não substitui uma verificação
do GPS físico, da execução diária completa ou do aplicativo do morador fechado.

### Resultado integrado — 24/10/2026, 14h37–14h39 (UTC−3)

- Dois clientes Firebase autenticados distintos, motorista e morador, foram
  executados dentro do aplicativo separado de validação no MuMu. Não se trata de
  iniciar os dois aplicativos de produção nem de usar os cadastros reais.
- A conta de morador tentou publicar GPS e recebeu `permission-denied`.
- O publicador do motorista enviou início e cinco posições fictícias. Os leitores
  do morador aceitaram snapshots confirmados pelo servidor e produziram início,
  aproximação, preparação e passagem, uma vez cada.
- Os quatro avisos foram confirmados pelo Android e verificados na central nativa,
  IDs 706–709 do canal operacional do pacote de validação, todos com SIMULAÇÃO.
- O evento público ficou `concluido`. O feedback “Foi coletado” foi gravado com o
  repositório do morador e lido novamente com `Source.server`.
- A verificação independente no emulador confirmou evento concluído, sessão da
  última posição correspondente e exatamente um documento de feedback dessa
  sessão, com resposta e horário do servidor.

O primeiro ensaio parou no bloqueio de HTTP local pelo Android. A correção foi
restrita ao flavor legado de validação: configuração de rede que permite HTTP
somente para `127.0.0.1` e o nega por padrão. Os manifests dos produtos não foram
alterados. Após recompilar, o fluxo foi concluído sem esse erro.

Evidências: `build/alert-firebase-device-result.log`,
`build/alert-firebase-emulator-result.json`,
`build/alert-firebase-notifications.json` e `build/alert-firebase-analyze.log`.
APK de validação integrado SHA256:
`E5159AB8ED992108D2685B0F2EFFCDCE70DBD8F0E4E2E52520B7150FBD37A96D`.
Esse APK substituiu apenas o alvo legado de simulação, não os dois produtos,
que continuam na versão 1.2.1, código 5. Não houve publicação de regras ou Hosting
nesta etapa, nem escrita no Firebase de produção.

A suíte Flutter completa foi repetida após esta etapa: **377 testes aprovados**.
A análise estática completa terminou sem problemas. Logs:
`build/alert-integrated-flutter-tests.log` e `build/alert-integrated-analyze.log`.
As regras não foram modificadas nesta etapa; a bateria anterior 102/102 continua
como evidência da fonte utilizada.

Após guardar as evidências, os emuladores temporários foram encerrados, as portas
8085/9099 deixaram de escutar e os encaminhamentos ADB correspondentes foram
removidos. O aplicativo separado ficou no MuMu com o resultado visível para revisão.

Permanecem pendentes: a tela completa dos produtos com seus ciclos de vida,
conexão ao Firebase de produção, GPS físico, reserva/encerramento operacional
com recibo e notificações em segundo plano. O sucesso deste contrato emulado não
deve ser apresentado como confirmação de coleta real.
