# Simulação de aviso e mapa do cidadão — 05/10/2026

## Implementação desta etapa

As quatro passagens do circuito São Brás foram extraídas das arestas identificadas da cópia OSM salva em docs/rotas/saobras-circuito-teste-v1.json: Gentil Bittencourt, Barão de Mamoré, Conselheiro Furtado e José Bonifácio. O catálogo de referência contém 113 segmentos de vias próximas da análise salva de 04/10/2026. Nenhuma coordenada foi enviada para novo serviço externo.

CollectionStreetMatcher associa TelemetryPoint ao trecho apenas dentro da cobertura do catálogo, com GPS recente e preciso, identidade da rua compatível e passagem inequívoca. Todas as outras ruas que cabem na incerteza são consideradas; não basta escolher a linha mais próxima. Rua paralela próxima ou cruzamento entre identidades de ruas impede confirmação. Geometrias que retornam sobre si ou passagens repetidas exigem desambiguação; o motorista pode fornecer ID da passagem ativa aprovado.

CollectionGpsAdapter aceita o mesmo tipo de ponto utilizado pelo GPS do motorista e produz a amostra mínima quando a associação é válida. Nesta etapa ele está ligado à simulação local; não foi inserido na gravação operacional real nem liberado para publicar a posição do caminhão.

CitizenCollectionDemo percorre, em memória, posição simulada → associação da rua → payload mínimo do publicador → confirmação simulada de horário → contrato público → consumidor → avaliador → aviso. A confirmação de servidor nesse fluxo é simulada explicitamente; não constitui teste de integração com Firebase real.

## Tela disponível no aplicativo de desenvolvimento

No painel do cidadão existe agora “Testar acompanhamento (simulação)”, somente em compilação de desenvolvimento. A tela identifica SIMULAÇÃO LOCAL, usa pontos fictícios sobre o desenho salvo de São Brás e não usa localização do cidadão, credenciais ou repositório de coleta.

A demonstração percorre a primeira passagem (Gentil Bittencourt), suficiente para verificar aproximação e passagem pelo ponto. O aviso ocorre apenas com avanço confirmado na mesma rua. O mapa esquemático aparece após o aviso válido, mostra caminhão azul e cidadão verde e mede distância pelo percurso. Antes do aviso, em posição incerta, após passagem, em pausa e no término, o acompanhamento não é apresentado como ativo. Só um aviso é contabilizado na passagem. Pausar ou sair da tela interrompe o temporizador; retomar exige novas posições para confirmar avanço. Reiniciar limpa o estado local.

Mapa esquemático de teste não substitui o mapa de Belém existente. A demonstração não cadastra programação para Canudos, não finaliza coleta e não altera escala, endereço ou preferências.

## Validação

Sete novos testes cobrem associação GPS, ruas paralelas/cruzamento, precisão e tempo, passagens repetidas, adaptador de TelemetryPoint, demonstração ponta a ponta em memória, pausa/reinício e interface que revela mapa somente após aviso. Os nove testes anteriores de aproximação também passaram após compartilhar a projeção geométrica.

Validação completa e evidências no MuMu registradas ao final desta documentação e no checklist. As regras não foram modificadas nesta etapa; os 51 testes locais anteriores permanecem como referência, sem publicação de regras em produção.

## Limites para operação real

O catálogo salvo é referência de teste e não certifica que todas as ruas, acessos ou obras atuais estejam representados. Uma via omitida pode causar associação errada mesmo com GPS preciso; não liberar o matcher operacionalmente sem revisão de cobertura e testes em campo. Confirmar o ponto de atendimento do cidadão continua pendente; CEP não determina sozinho o imóvel. O mapa desse circuito continua sem homologação para o tamanho do caminhão.

Publicação real do canal, autorização administrativa por sessão, vínculo com a programação/local atendido, GPS real, permissões de aviso, persistência por conta e entrega com aplicativo fechado continuam pendentes. Esta etapa demonstra o fluxo no aplicativo sem ativar coleta real e sem mudar o plano gratuito ou o login por e-mail. CPF segue preparado e desativado conforme escolha do usuário.

## Resultado final

Análise Flutter sem avisos e 187 testes completos aprovados. APK do cidadão compilado, copiado para D:\Desenvolvimento\entregas\rotalimpa\rotalimpa-cidadao-debug.apk e instalado no MuMu com substituição, preservando sessão e dados.

Conferência nativa: painel manteve a conta e vinculou Canudos pelo cadastro. Durante esta conferência já apresentou a publicação disponível de terça/quinta/sábado, manhã; esta etapa não criou nem alterou esse cronograma. Botão de teste aberto pelo painel. Antes do início: zero avisos, mapa oculto. Durante a execução: um aviso, identificação da mesma rua e mapa com posições simuladas. Evidência visual inspecionada mostrou distância restante de 28 m pelo percurso. Em ponto incerto, o acompanhamento foi ocultado; no término da primeira execução, ficou concluído com um aviso. Testes cobrem também pausa e cancelamento da tela.

Evidências em D:\Desenvolvimento\temporarios: cidadao-demo-painel.xml, cidadao-demo-antes.xml, cidadao-demo-aviso.xml/.png, cidadao-demo-mapa.xml, cidadao-demo-mapa-atual.png e cidadao-demo-final.xml. Log da suíte completa: cidadao-demo-flutter.log.

Para experimentar: Minha Coleta → Testar acompanhamento (simulação) → Iniciar teste. A abertura do mapa depende da posição confirmada; perto de pontos ambíguos ele pode desaparecer temporariamente. A coleta real segue pendente das homologações e integrações descritas acima.
