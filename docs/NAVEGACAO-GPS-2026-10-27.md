# GPSColetaRT — mapa com mais espaço (27/10/2026)

## Alteração

A navegação deixa de sobrepor o cabeçalho completo do motorista, o painel de
estado normal, a instrução de manobra, quatro botões flutuantes e o resumo
expandido. A tela principal passa a ter:

- Próxima manobra e distância restante no topo, com acesso ao menu.
- Nome do percurso, progresso, pausar/iniciar/retomar e centralizar na faixa inferior.
- Detalhes do motorista, veículo, turno, contadores, sincronização, simulação e
  finalização em uma janela deslizante rolável, aberta pelos três pontos.
- Avisos de desvio, perda de autorização e pendências de envio continuam visíveis.

O mapa usa margens menores para enquadrar o caminhão na área livre. Pontos de
interesse comerciais, transporte público e prédios 3D são ocultados para destacar
ruas, seta do veículo e traçado. Geometria, acompanhamento GPS, regras de alertas,
persistência e confirmação de encerramento não foram alterados.

## Verificação

Os testes de interface verificam espaço livre entre painéis, ações nos detalhes,
tela pequena com fonte ampliada, paisagem sem sobreposição, finalização parcial,
pausa/retomada da simulação e bloqueios de GPS/simulação em encerramento pendente.
Os testes antigos foram adaptados para abrir os detalhes antes de finalizar,
preservando as verificações de confirmação, cancelamento e dados salvos.

Evidências: `build/navigation-layout-focused-tests.log`,
`build/navigation-layout-all-tests.log` e `build/navigation-layout-analyze.log`.
Versão preparada: GPSColetaRT 1.2.2 (código 6).

A suíte completa terminou com **381 testes aprovados**, e a análise estática
completa não encontrou problemas. As verificações direcionadas de navegação e
operação passaram nos 16 cenários executados.

## Entrega

APK compilado e instalado no MuMu existente com atualização que preserva os dados.
Versão e código confirmados no Android: 1.2.2 / 6. A navegação foi conferida na
prévia do percurso Canudos/São Brás, com área central livre e os novos controles.
Não foi iniciada coleta real pelo assistente. Durante a conferência, o usuário
também interagiu com a simulação; não foi interferido em seu progresso.

APK: `build/app/outputs/flutter-apk/app-caminhao-release.apk`.
SHA256: `AB0C4BF98EAA2D99CAC10A838F533B7EC9F706E5E113B98B3C7B3FB22CCC8FE7`.
Captura da tela: `build/gps-navigation-1.2.2.png`.
Não houve alteração de regras, dados operacionais ou publicação de Hosting.
