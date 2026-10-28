# Canal seguro de acompanhamento — 05/10/2026

## Estado de ativação

Código, contrato e regras preparados e validados localmente. NÃO publicados no Firebase real. Nenhum vínculo, sessão ou posição foi criado em produção. O aplicativo instalado mantém cronograma pelo cadastro, login por e-mail, mapa de Belém e alertas indisponíveis. CPF continua preparado sem ativação; faturamento não foi alterado.

## Canal separado e mínimo

acompanhamento_publico/{idPublico} recebe somente municipioId, sessaoId, passagemId, ruaId, revisao, latitude, longitude, precisao, observadoEm, atualizadoEm, status e publicado. Não recebe nome, e-mail, CPF, UID, identidade privada do veículo ou ID da rota operacional. IDs públicos e de sessão devem ser opacos, criados para a coleta, sem derivação de identidades pessoais.

vinculos_acompanhamento/{idPublico} guarda a associação privada autorizada pela administração: rotaId, veiculoId, habilitado, revisao, sessaoId e passagens (mapa de passagem para identidade de rua). Cidadão não lê esse vínculo. Motorista só consulta vínculo de rota atribuída, sem listar todos. Somente administração altera a autorização.

As novas regras locais permitem ao motorista atribuído enviar apenas a sessão, revisão e passagem aprovadas e com veículo correspondente à escala. Campos adicionais são rejeitados também para publicação administrativa. Observação deve ter até 30 segundos, não estar no futuro, ter precisão positiva até 15 m e usar atualizadoEm do servidor. Leitura pontual autenticada depende de publicação e vínculo habilitado; listagem da frota pública não é permitida. Coleções operacionais privadas mantêm as restrições anteriores.

## Caminho no código

- ApprovedCollectionPublisher: prepara campos mínimos a partir de posição com associação confirmada e envia ao documento público. É separado da gravação operacional; ainda NÃO está chamado pelo GPS do caminhão.
- PublicCollectionFeed: assina um ID público aprovado. Ignora cache e escritas ainda pendentes. Revalida a idade localmente a cada segundo, mesmo sem novos documentos; fecha assinatura e temporizador ao cancelar. Erro ou documento inválido retira a posição e mantém erro explícito.
- PublicCollectionSample: valida todo o contrato antes de converter em CitizenTruckSample. Pausa, conclusão, retirada e idade excessiva tornam a amostra indisponível.
- CitizenApproachSession: liga amostras públicas ao avaliador por rua. Exige dois registros ordenados, ignora repetição/regressão, reinicia comparação ao mudar sessão ou passagem e interrompe acompanhamento ao perder fonte. A localização confirmada do cidadão ainda precisa ser fornecida pela integração.

Não existe nova fila offline da aplicação para esse canal. O SDK Firestore pode manter uma escrita pendente mesmo após timeout; as regras de idade impedem que GPS velho seja posteriormente aceito como atual. A gravação privada existente e sua fila offline não foram alteradas.

## Validações

Oito testes novos no emulador Firestore, com escrita/leitura reais pelo SDK: autor atribuído, isolamento público/privado, campos e horários inválidos, autorização administrativa, revogação, perda de atribuição, pausa/conclusão/retirada e escala por UID com e-mail alterado. Todos os 51 testes de regras passaram, incluindo os 43 anteriores.

Dez testes Flutter novos: sete de contrato/publicador/coordenador e três de assinatura em tempo real. Cobrem dados privados rejeitados, posição fora de ordem, mudança de sessão, expiração, cache, escrita pendente, erro, cancelamento e ID inválido. Análise e suíte completa registradas ao final do checklist. Logs em D:\Desenvolvimento\temporarios\cidadao-feed-regras.log e cidadao-feed-flutter.log.

## Pendências de ativação real

1. Cadastrar geometria e identidades confiáveis das passagens, distinguindo coleta de deslocamento. Definir sessão operacional e autorização administrativa por coleta. Não reutilizar automaticamente o percurso de teste como coleta real.
2. Integrar precisão real, timestamp GPS e associação confiável à passagem no produtor do caminhão. O modelo operacional atual não fornece esse contexto completo; não declarar confirmed=true apenas porque o caminhão está perto de uma linha.
3. Disponibilizar o ID público correto para o cidadão com associação à programação/local atendido, sem consulta irrestrita à frota.
4. Confirmar localização atual do cidadão na rua atendida. CEP serve ao cronograma e não determina sozinho o ponto do imóvel.
5. Comparar regras de produção com a versão local antes de publicar e validar ponta a ponta com uma coleta identificada como teste.
6. Integrar interface, persistência de duplicados por conta/sessão, permissões de aviso e estratégia de segundo plano. Atualmente não há notificações reais nem mapa após alerta.

Revogação do vínculo nega novas leituras/escritas, mas o listener da posição não observa diretamente mudanças do vínculo privado; posição já recebida pode permanecer até a expiração, no máximo 30 segundos após o GPS. Considerar sinal público de retirada na integração administrativa para remoção imediata. O controle local de duplicados deve ser reiniciado na troca de conta e persistido antes da ativação de notificações.

Resultado final: análise Flutter sem avisos, 180 testes do aplicativo e 51 testes de regras aprovados. Não foi necessário recompilar/reinstalar o APK, pois o novo canal ainda não é ativado pela interface.
