# Pequena diferença de relógio interrompia o acompanhamento

No ensaio do ciclo diário completo, uma observação válida foi enviada como
`2026-10-27T21:53:06.224184Z`, enquanto o servidor registrou o pedido em
`2026-10-27T21:53:06.207Z`. A diferença de cerca de 17 ms fazia a regra
`observadoEm <= request.time` negar a atualização pública. A reserva e o evento
de início passavam, mas as posições seguintes podiam falhar de modo intermitente.
A cobertura de execução das regras confirmou a expressão que rejeitou o pedido.

## Correção

- A regra pública aceita uma margem máxima de dois segundos de relógio adiantado.
  Precisão, idade máxima de 30 segundos, autoria, escala, rua e revisão permanecem
  exigidas como antes.
- O leitor admite a mesma margem entre horário observado e confirmação do servidor.
  Sua disponibilidade continua esperando o relógio local alcançar a observação
  e a confirmação: não mostra uma posição antes de seu horário.
- Durante uma espera de até dois segundos, o leitor conserva somente uma amostra anterior ainda válida da mesma sessão, revisão, rua e passagem. O temporizador promove a nova posição quando seu horário chega. Cache, erro de acesso, pausa, retirada de publicação ou troca da ocorrência limpam essa espera; uma posição vencida nunca é prolongada.
- Observações muito futuras, antigas, sem precisão ou sem autorização continuam
  rejeitadas. Não se troca o horário original do GPS por um horário novo para
  apresentar uma observação velha como recente.

Regressões incluídas: diferença de 17 ms, fronteira de dois segundos, espera até
o horário tornar-se válido, rejeição de grande diferença/observação antiga e
atualização do documento público pelas regras correntes.

Evidências: `build/daily-integrated-rule-coverage.json`,
`build/clock-skew-flutter-tests.log`, `build/clock-skew-security-tests.log`,
`build/clock-skew-all-flutter-tests.log` e `build/clock-skew-analyze.log`.
Versão preparada para os produtos: 1.2.3, código 7.

## Validação e publicação das regras

- 387 testes Flutter e 104 testes das regras passaram. A análise estática completa
  terminou sem problemas.
- O ciclo diário no MuMu concluiu com quatro avisos, cinco posições, retomada
  preservada, um recibo e um feedback, confirmados no banco isolado.
- Regras publicadas e fonte conferida no projeto rota-limpa-gps:
  `projects/rota-limpa-gps/rulesets/56162fa5-b96d-4f16-99e1-e5aa2e0d480b`.
- SHA256: `7839814e821544627c4a610a4208b4404bdf120b62595dfbb775ce06d79db428`.
  Base e recibo: `build/clock-skew-live-before.json` e
  `build/clock-skew-publication.json`. A base ativa foi verificada novamente antes
  de publicar, e a fonte publicada corresponde à compilada e testada.

## Entrega concluída — 27/10/2026, 19h33 (UTC−3)

GPSColetaRT e Rota Limpa foram compilados das entradas de produção com alertas por GPS simulado desativados, e atualizados no MuMu por instalação que preserva dados. Os dois pacotes confirmaram versão 1.2.3, código 7. A permissão de notificações do morador permaneceu concedida.

APKs: `build/app/outputs/flutter-apk/app-caminhao-release.apk` e `app-cidadao-release.apk`. SHA256 registrados em `build/clock-skew-apk-hashes.json`:

- Motorista: `d9ba841d9c9ebed94b870e1bda09faf03d8f30a281f9ceeb8b7c9fea4de8c43c`.
- Morador: `9461af79fc75501a06ce2fdcb1e0f642048f33466b41d33afab5707272fce342`.

Administração publicada em https://rota-limpa-gps.web.app/. A versão online confirmou 1.2.3/7 e o SHA256 de `main.dart.js` correspondeu ao local: `72bacdad8e3e31cd9398417979688d13bf8e6d4229404fa7c7eea34662720305`. Evidências: `build/clock-skew-hosting-deploy.log` e `build/clock-skew-hosting-verification.json`.

A guarda adicional de continuidade durante espera de relógio passou pela suíte Flutter final de 387 testes; o ensaio nativo do ciclo ocorreu antes dessa guarda. O teste operacional com GPS físico continua distinto dessa validação isolada.
