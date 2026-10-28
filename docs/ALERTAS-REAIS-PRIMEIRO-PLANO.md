# Alertas reais com o aplicativo aberto

Preparação em 09/10/2026. Conta e linha conferidas no Firebase; nenhum vínculo foi aprovado automaticamente.

## Implementação

- GPSColetaRT publica uma posição mínima em acompanhamento_publico somente quando há configuração administrativa aprovada, escala vigente, dia de coleta, rua reconhecida e GPS recente com precisão de até 15 m. Posições simuladas, demonstrativas e marcadas como mock pelo Android são recusadas.
- O horário de observação é o horário real da leitura GPS, sem renovar posições antigas com a hora do recebimento.
- Pausar, encerrar ou sair da tela interrompe a publicação e tenta informar a pausa. O morador também expira a posição em 30 s se houver perda de conexão.
- Minha Coleta consulta apenas o vínculo do usuário conectado; nunca consulta a frota privada. O ponto salvo precisa ser aprovado e coincidir com o cadastro atual.
- Aviso inicial na primeira posição confirmada de uma passagem anterior ou igual à do morador. Avisos de proximidade exigem duas posições indicando avanço na mesma rua, com distância pelo percurso (300 m e 80 m). A passagem requer duas posições distintas pelo menos 30 m além do ponto, dentro de 20 s.
- Notificações Android reais usam canal próprio e deduplicação persistente de chaves SHA256, sem dados pessoais em texto. A tela oferece Ativar avisos de coleta; a permissão deve estar concedida.
- Mapa abre somente pelo botão após a etapa de aproximação; mostra percurso laranja, caminhão verde e ponto azul. Desaparece do painel após passagem confirmada ou indisponibilidade da fonte.

## Aprovação na plataforma

Percursos e testes → percurso desejado → Alertas reais.

1. No mapa, identifique os trechos na ordem do percurso. Toque no fim da rua, informe o nome e adicione o trecho. Repita até o último ponto. Uma linha com várias ruas não é tratada como uma única rua.
2. Desenhe as ruas vizinhas que podem se confundir com o GPS e informe seus nomes conforme o mapa. A confirmação exige revisão de todas as ruas na cobertura mostrada, não apenas adicionar uma rua qualquer.
3. Informe o e-mail de um morador com ponto salvo. A primeira versão permite uma associação por linha; bloqueia substituição de outro morador já associado.
4. Confirme a revisão e a senha administrativa. O serviço verifica que o percurso, escala e ponto não mudaram, que motorista/veículo continuam disponíveis e que a associação geométrica é inequívoca.
5. A associação vale por 30 dias, mantém os dias da escala e registra auditoria. Reaprovar após alterar o ponto, o percurso, a revisão ou a atribuição.

## Publicação pendente

firestore.real-alerts.patch.rules acrescenta apenas os três canais novos à base atualmente publicada. A compilação da candidata foi conferida no serviço Firebase sem publicação. scripts/publish_real_alerts.py verifica novamente a base e a compilação antes de permitir --publish. Não publicar o arquivo geral firestore.rules ou firestore.admin-security.rules, que contêm outros rascunhos.

Base preservada: projects/rota-limpa-gps/rulesets/cf8d5923-112d-41ef-b9f5-81e1df95d9cf.
Candidata: SHA256 80d2c14d2793f5dedce8d5b7675e875a324ea54515778c1f7794ccc3f29c4c25.

## Validação e limites

43 testes Dart passaram (contrato, calendário, ruas vizinhas, jornada, expiração, simulação e persistência do motorista). Sete testes das novas permissões passaram em emulador local, com auxiliares de autenticação/atribuição para o cenário isolado. A candidata formada sobre a base real compilou no Firebase. Arquivos alterados sem avisos na análise direcionada.

Ainda necessários: publicar as regras com autorização, revisar efetivamente as ruas da LINHA-01, aprovar a associação, instalar as versões geradas e validar com GPS real no dia programado. Não foi comprovado um alerta real recebido pelo morador nesta etapa.

Esta versão funciona com o app do morador aberto. Não há serviço de notificações com o app fechado. Ela depende da revisão completa do catálogo, da qualidade do GPS e da internet. Cruzamentos, ruas sobrepostas ou passagem repetida sem desambiguação são recusados. Ponto muito perto do fim de um trecho pode não permitir as duas leituras exigidas após a passagem; esse cenário requer aperfeiçoamento antes de ampliar a operação.
