# Execução diária e retomada — 24/10/2026

Atualização posterior nesta data: os sete testes legados citados no histórico
abaixo foram migrados e passaram; a revisão posterior dos alertas aprovou 376
testes Flutter e 102 testes de regras. Ver VALIDACAO-ALERTAS-2026-10-24.md.

## Fluxo implementado

- A identidade da sessão é salva no aparelho antes de qualquer tentativa de início.
- O GPSColetaRT confirma no servidor a execução da etapa no dia operacional de
  Belém (UTC−3) e a reserva exclusiva da escala, na mesma transação.
- O GPS permanece parado se o início não for autorizado, não houver conexão ou
  não for possível salvar o progresso local.
- Duas sessões diferentes não podem iniciar a mesma etapa no mesmo dia. Uma
  escala também não executa duas etapas ao mesmo tempo.
- Pausar ou fechar o mapa para primeiro o GPS; a comunicação da pausa vem depois.
  A reserva continua válida, sem expiração automática por idade do GPS.
- Retomar usa a mesma sessão e o progresso já salvo. Outro aparelho sem essa
  sessão local não assume silenciosamente a execução.
- O encerramento completo ou parcial grava os históricos, confirma a execução
  diária e libera a reserva na mesma transação. Retentativas usam o mesmo recibo.
- A administração não pode cancelar uma escala com execução reservada, mesmo
  antes da primeira posição GPS. A reivindicação de outra escala também considera
  execuções pendentes, inclusive quando a vigência da atribuição antiga terminou.
- O aplicativo observa a conta e a escala. Revogação confirmada pelo servidor
  interrompe o GPS e bloqueia retomada/encerramento, mantendo o progresso local.
  Uma falha de rede ou uma leitura de cache não é tratada como cancelamento.
- O motorista recebe prioridade para suas pendências locais; novas ofertas não
  são consultadas enquanto o resumo aponta coleta pausada, aguardando confirmação
  ou necessitando revisão.

## Dados e permissões

`execucoes_diarias/{rotaId}_{AAAA-MM-DD}` registra a sessão, a escala, o motorista,
o identificador operacional, os horários, o estado e o recibo final. Não armazena
o traçado GPS. `escalas/{id}/controle/execucao` mantém a reserva atual da escala.

Estados persistidos: coletando, pausado e concluído. O cancelamento anterior ao
início pertence à escala. Revogação de autorização é um bloqueio local; não é
convertida automaticamente em conclusão ou exclusão da execução.

O motorista acessa seus registros individuais. A administração consulta registros
individuais e os controles; listagem de execuções e acesso por moradores são
negados. A leitura do controle por motoristas do terminal permite verificar se
uma oferta pode ser assumida. Não se ampliam as permissões do canal público.

## Verificação

- 364 testes Flutter aprovados e análise estática sem problemas.
- 44 testes das regras aprovados, incluindo início concorrente, disputa entre
  início e cancelamento, reserva mantida na pausa, exclusividade por etapa,
  privacidade, revogação, recibo obrigatório e liberação da próxima etapa.
- A suíte geral manteve 47/54 cenários aprovados. As mesmas sete falhas legadas
  do acompanhamento público continuam registradas; não houve relaxamento para
  fazê-las passar.
- Builds administrativos e GPSColetaRT 1.2.0, código Android 4, gerados.
- Rota Limpa 1.1.1, código 3, e GPSColetaRT 1.1.0, código 2, foram confirmados
  instalados no MuMu antes desta atualização. Isso confirma instalação, sem
  substituir uma validação completa de notificações em campo.

Evidências locais: `build/daily-flutter-tests.log`, `build/daily-analyze.log`,
`build/daily-security-tests.log` e `build/daily-regression-security.log`.
Fonte das regras anteriores e recibo de publicação: `build/daily-live-before.json`
e `build/daily-publication.json`.

## Publicação e instalação confirmadas

- Regras ativas verificadas: `72d37b4c-a5d7-4438-8cde-a98d04ea3d64`.
- Hosting publicado; `main.dart.js` retornou HTTP 200 e seu hash correspondeu ao
  build administrativo local.
- GPSColetaRT instalado com atualização sobre o pacote existente, sem apagar os
  dados. O Android confirmou versão 1.2.0, código 4, Android mínimo 24 e alvo 36.
- APK: `build/app/outputs/flutter-apk/app-caminhao-release.apk`, 84.964.882 bytes.
  SHA256: `58BC5F5093C8247F8C64E817B57CBDCACB3A0BCA7E05DC3F6E969EC9C5262992`.
- Abertura conferida no MuMu, com sessão preservada. A tela Minha escala mostrou
  “Nenhuma escala atribuída para hoje”. Não foi criada nem iniciada uma coleta
  operacional para contornar essa condição. Evidência: `build/gpscoleta-1.2.0-mumu.png`.
- O Rota Limpa permaneceu instalado na versão 1.1.1, código 3.

## Limites da entrega

- A confirmação de início exige internet; depois disso, posições e progresso
  continuam com a persistência local já existente. Pausa sem confirmação mantém
  a reserva e informa a pendência.
- O protocolo novo depende da atualização do GPSColetaRT. Versões antigas não
  criam a reserva diária; a compatibilidade com o envio antigo foi preservada.
- Coletas antigas salvas antes deste protocolo podem encerrar pelo fluxo anterior;
  não são migradas ou descartadas automaticamente. A retomada com GPS passa pelo
  novo controle.
- Uma etapa concluída não abre outra sessão no mesmo dia. Uma nova ocorrência é
  admitida no próximo dia programado. Ações administrativas de recuperação de
  execução abandonada ainda precisam de fluxo próprio e auditoria.
- Sem rede não é possível saber imediatamente que a administração revogou a
  autorização. O servidor rejeita gravações não autorizadas e a observação será
  atualizada quando a conexão retornar.
- Notificações em segundo plano e validação ponta a ponta com um caminhão real
  permanecem fora desta entrega. Nenhuma coleta foi iniciada em produção para
  testar o protocolo.
