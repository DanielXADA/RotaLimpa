# Desenho no mapa e teste de proximidade com GPS real

Este teste usa um caminhão fictício controlado pela administração e a localização real do aparelho do morador. Mantenha ambos os aplicativos abertos e conectados à internet. Não é uma coleta real e não valida execução em segundo plano.

## Preparar o celular

1. Instale o APK de teste em D:\Desenvolvimento\entregas\rotalimpa\rotalimpa-cidadao-teste-proximidade.apk. É uma distribuição interna de teste, com assinatura de desenvolvimento; não foi publicada em loja.
2. Entre com uma conta de morador cadastrada no mesmo Firebase. Informe esse mesmo e-mail na administração ao preparar o teste.
3. Na página Minha Coleta, abra **Teste de proximidade com GPS real**. O botão só aparece nas compilações com PROXIMITY_TEST_ENABLED=true.
4. **Testar notificação do aparelho** verifica a autorização de notificações do Android, independentemente da aproximação. Esse botão não representa caminhão se aproximando.

## Desenhar na administração

1. Abra http://127.0.0.1:8090/, aba **Percursos**, botão **Desenhar percurso no mapa**.
2. Use zoom e arraste o mapa até a rua do teste. Se souber as coordenadas, o campo de centralização aceita latitude, longitude com ponto decimal.
3. Clique sobre a rua para marcar início, pontos intermediários e fim, na ordem que o caminhão deve seguir. Marque todas as curvas e use no máximo 150 m entre pontos. A linha é manual: não existe ajuste automático às vias nesta etapa.
4. Escolha um começo suficientemente distante e um fim depois da posição do celular. Se o início já estiver a menos de 300 m pelo trajeto, o alerta pode acontecer logo após os primeiros avanços.
5. Desenhe também ruas paralelas ou cruzamentos próximos usando **Adicionar rua vizinha**. Essas linhas laranja são referências para rejeitar GPS que possa pertencer a outra rua; o caminhão não percorre essas referências. Há até 12 ruas vizinhas, com até 400 pontos por geometria.
6. Marque a conferência somente após verificar o traçado e todas as vias que possam se confundir com o GPS. O catálogo manual é uma hipótese de teste: não garante completude do mapa nem libera uso operacional.
7. Salve. O desenho entra no catálogo de percursos com liberação operacional pendente. A revisão e uma escala administrativa são necessárias antes de usar esse desenho no aplicativo interno do caminhão. Nada muda na escala atual ao salvar.

## Conectar a simulação

1. No percurso salvo e conferido, informe o e-mail do morador e clique **Preparar teste para este morador**. Só essa conta e a administração podem ler o documento de teste; moradores não podem mover o caminhão nem listar os testes.
2. Copie o código gerado para o APK. No celular, clique **Conectar ao teste**, autorize localização precisa e notificações. O GPS do morador não é enviado ao Firebase.
3. Aguarde precisão de 15 m ou melhor. Em ambientes fechados a precisão pode ser insuficiente; o teste não substitui GPS ruim por uma posição fictícia.
4. Na administração, clique **Iniciar simulação**. O caminhão avança 30 m pelo desenho a cada 4 segundos. A velocidade é apenas uma configuração de teste.
5. O aviso exige cidadão no percurso à frente, GPS recente e preciso, duas posições confirmadas do caminhão avançando e distância de até 300 m pelo trajeto. Posição compatível com mais de uma rua do catálogo bloqueia o aviso.
6. O início gera o primeiro aviso quando a associação ao percurso está confirmada. A aproximação a até 300 m pelo percurso libera o botão **Acompanhar caminhão**; o mapa só aparece ao tocar nele. A até 80 m, ocorre o aviso de quase chegada. A passagem exige duas posições distintas, pelo menos 30 m além do ponto, e encerra o acompanhamento naquela sessão. Pausa, posição ambígua ou dados antigos suspendem o mapa. Conexão tardia recebe a etapa atual, sem repetir os avisos anteriores.
7. Use **Pausar** para interromper e **Reiniciar teste** para voltar ao começo em uma nova sessão. Deixar o aplicativo do morador suspenso desconecta o teste e interrompe o GPS; reconecte ao voltar. Se a administração fechar sem conseguir publicar pausa, as posições expiram em no máximo 30 segundos.

## Limites e verificações

Sem FCM, Functions, contratação de plano Blaze ou serviço permanente de segundo plano. Notificação é local no Android, gerada pelo aplicativo aberto. Deduplicação permanece na memória da tela por sessão; reiniciar o processo pode permitir novo aviso para um teste em andamento. O catálogo de ruas é manual e precisa incluir as vias vizinhas; não foi adicionada detecção automática de todas as ruas nem homologação do caminhão. Geometrias de teste não são liberadas automaticamente para operação.

Teste do código: 201 testes Flutter aprovados; análise sem avisos; 54 testes de segurança aprovados no emulador. A interface web exibiu mapa real, aceitou pontos e salvou um percurso técnico de 94 m com catálogo não conferido; simulação corretamente bloqueada nesse desenho. APK debug instalado no MuMu preservou o login. O Android registrou uma notificação real de verificação, canal rotalimpa_teste_proximidade, importância alta; isso não é prova de aproximação real em um telefone físico. Regras do canal isolado testes_proximidade publicadas e confirmação da versão ativa conferida no Firebase em 05/10/2026: ruleset ff7649f7-85f8-4781-b0a5-e9e12758bcde. As regras anteriores foram preservadas, acrescentando apenas o bloco do teste. A aproximação completa entre a simulação e o GPS do APK ainda precisa de validação; o teste físico também permanece pendente.


## Botão de preparação desativado

Se o botão Preparar teste para este morador estiver desativado e o percurso indicar conferência pendente, o bloqueio não depende do e-mail. Use Revisar percurso e salvar nova versão. O desenho existente será reaproveitado e o registro anterior ficará preservado. Confira o traçado e as ruas vizinhas, marque a conferência e salve. Na nova versão conferida, informe o e-mail do morador e prepare o teste. Não marque a conferência sem verificar o mapa.
