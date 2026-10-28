# Ciclo diário completo — validação controlada (27/10/2026)

## Escopo

O primeiro item de “Próximas prioridades” foi exercitado em um ambiente isolado,
sem modificar contas, programações ou execuções de produção. O pacote separado
Rota Limpa • Validação (`com.example.coleta_gps`) usa dois clientes autenticados
fictícios, as regras correntes e os repositórios operacionais dos aplicativos.

Projeto obrigatório: `demo-rotalimpa-device`. Auth e Firestore usam exclusivamente
`127.0.0.1:9099` e `127.0.0.1:8085`, com encaminhamento ADB ao MuMu. O código valida
o projeto e o destino antes de operar. São usadas coordenadas sintéticas; não
se altera a proteção dos alertas públicos contra Fake GPS dos produtos. A flag `simulatedOperation`
permanece falsa apenas dentro desse projeto demo para exercitar o contrato real
de publicação, com notificações explicitamente marcadas como SIMULAÇÃO.

## Critérios de aceite

1. Reservar execução diária e trava da escala antes da primeira posição GPS.
2. Impedir outra sessão para a mesma etapa/dia sem substituir a identidade.
3. Pausar e retomar preservando horário de início, sessão e reserva.
4. Enviar cinco posições pelo repositório operacional e pelo publicador de alertas;
   a conta do morador não pode publicar GPS.
5. Receber quatro etapas e avisos Android: início, acompanhamento, preparação e
   passagem, com retirada do acompanhamento ao final.
6. Confirmar histórico pessoal, recibo global, conclusão da execução e da trava,
   fila sem pendências e retirada do veículo ativo.
7. Reenviar o mesmo encerramento sem criar outro histórico.
8. Responder “Foi coletado” com confirmação do servidor. A verificação independente
   deve encontrar um recibo, cinco pings e um feedback dessa sessão.

## Como repetir

Iniciar uma sessão nova dos emuladores, sem importar dados anteriores, a partir
da raiz do projeto. Em um terminal PowerShell:

```powershell
. D:/Desenvolvimento/ambiente.ps1
$env:FIREBASE_EMULATORS_PATH='D:/Desenvolvimento/caches/firebase-emulators'
$env:JAVA_TOOL_OPTIONS='-Duser.language=en -Duser.country=US'
node test/firebase/node_modules/firebase-tools/lib/bin/firebase.js emulators:start --config firebase.device-validation.json --only auth,firestore --project demo-rotalimpa-device
```

Em outro terminal, após os serviços indicarem que estão prontos:

```powershell
. D:/Desenvolvimento/ambiente.ps1
node tool/seed_alert_device_emulator.cjs
adb connect 127.0.0.1:16416
adb -s 127.0.0.1:16416 reverse tcp:8085 tcp:8085
adb -s 127.0.0.1:16416 reverse tcp:9099 tcp:9099
flutter build apk --release --flavor legacy --target tool/alert_firebase_device_validation.dart --dart-define=ROTALIMPA_ALLOW_MOCK_GPS_ALERTS=true
adb -s 127.0.0.1:16416 install -r build/app/outputs/flutter-apk/app-legacy-release.apk
adb -s 127.0.0.1:16416 shell am start -n com.example.coleta_gps/.MainActivity
```

Conferir o endereço ADB da instância antes de repetir em outro dispositivo. No
aplicativo de validação, iniciar o teste, aguardar a conclusão e responder ao
feedback. Se o Android solicitar notificações, o usuário concede a permissão.

```powershell
node tool/seed_alert_device_emulator.cjs --verify-daily
```

O relatório fica em `build/daily-integrated-emulator-result.json`. Encerrar os
emuladores e remover os dois encaminhamentos ADB após guardar os resultados.
Não repetir no mesmo emulador de banco já concluído: a etapa diária deve continuar
bloqueando uma segunda execução; iniciar outro processo isolado para novo ensaio.

## Limites

Este teste não comprova GPS físico, notificações com o morador fechado, operação
no Firebase de produção nem todas as telas e ciclos de vida dos dois produtos.
A validação operacional real continua pendente no checklist. O teste usa os
repositórios, coordenador diário, publicadores e leitores reais com dados fictícios;
o orquestrador de tela TrackingCubit possui testes separados.

A definição de compilação acima habilita o rastreamento diagnóstico da ponte de
GPS somente neste pacote isolado. Os produtos normais são compilados com
`ROTALIMPA_ALLOW_MOCK_GPS_ALERTS=false`. As amostras são geradas pelo ensaio, não
por um aplicativo de Fake GPS. Valores de tempo, distância e progresso do recibo
são dados sintéticos; o teste verifica persistência e consistência, não mede uma
coleta física.

## Preparação corrigida no primeiro ensaio

A reserva, bloqueio da segunda sessão e retomada passaram. O envio privado de
GPS foi corretamente negado porque a escala sintética não tinha `emailRegistro`,
exigido pelo contrato de atribuição por UID. Esse campo foi acrescentado somente
à fixture local, sem relaxar regras. A fila SQLite do ensaio passou a usar um
arquivo exclusivo por execução, preservando tentativas anteriores e impedindo
que pings pendentes de outro teste contaminem a contagem do próximo ensaio.

## Falha de relógio encontrada e corrigida

O envio privado passou após corrigir a fixture, mas o acompanhamento público
falhou de forma intermitente. A cobertura das regras confirmou observação cerca
de 17 ms adiantada em relação ao servidor. A correção limitada da margem de
relógio está documentada em ALERTAS-RELOGIO-2026-10-27.md e foi validada com testes
de fronteira e nova execução do ciclo. Não se reenfileiram posições públicas antigas.

## Resultado final isolado — 19h06 a 19h08 (UTC−3)

Os oito critérios de aceite passaram. O coordenador diário reservou antes do GPS,
recusou uma sessão concorrente e preservou início/sessão na retomada. Os quatro
avisos foram publicados no Android. O repositório operacional confirmou históricos
pessoal/global, cinco pontos, execução/trava concluídas e retirada do veículo
ativo. Repetir o mesmo pedido de encerramento manteve um único recibo. O feedback
foi relido com Source.server e confirmado por uma segunda consulta administrativa
ao emulador, sem participação dos cadastros reais.

Evidências: `build/daily-integrated-device-result.log`,
`build/daily-integrated-emulator-result.json`, `build/daily-integrated-build.log`
e `build/daily-integrated-analyze.log`. Os emuladores e encaminhamentos ADB foram
encerrados depois de guardar os resultados.
