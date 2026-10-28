# Cancelamento de escalas sem veículo — 24/10/2026

## Entrega

Arquivo e cancelamentos → Escalas permite retirar ofertas disponíveis e cancelar
escalas assumidas pelo motorista sem exigir um veículo cadastrado. O cancelamento
usa uma transação: conserva os dados da atribuição no histórico, libera o perfil
somente se ele ainda aponta para essa escala, cancela somente suas rotas e grava
auditoria. Repetir uma solicitação já concluída não duplica a auditoria.

Ofertas reivindicadas não criam reservas semanais, portanto o cancelamento não
cria nem modifica reservas desse modelo. Escalas administrativas continuam
liberando somente as reservas que lhes pertencem, sem apagar outra escala.

O acompanhamento em `veiculos_ativos` é consultado pelo identificador de execução
nas ofertas e pelo nome do veículo no modelo administrativo. Qualquer estado
que não seja `concluido`, inclusive pausado ou com posição antiga, bloqueia a
operação. Não se usa a idade do GPS para presumir que uma coleta terminou.

O arquivamento de ofertas exige cancelamento prévio. Restaurar uma oferta
arquivada mantém o estado Cancelada e a atribuição histórica; não a disponibiliza
novamente. Para uma nova operação, prepare uma nova escala. A ação de reconciliar
um veículo deixou de aparecer em escalas reivindicadas sem veículo.

## Proteções e validação

- Reautenticação administrativa recente continua obrigatória.
- As regras de cancelamento aceitam apenas status e horário, sem permitir troca
  de motorista, terminal, veículo ou percurso nessa operação.
- O perfil deve deixar de apontar para a escala na mesma transação. Um vínculo
  posterior com outra escala pode ser preservado.
- Arquivar/restaurar altera apenas status, marca de arquivo e horário.
- O cálculo da chave de turno nas reservas é reutilizado para manter escalas
  administrativas com sete dias dentro do orçamento de avaliação do Firestore.
- 354 testes Flutter aprovados; análise estática sem problemas; build web release.
- 33 testes das regras correntes aprovados: reivindicação/cancelamento (13),
  administração e reservas semanais (20). Nenhuma escala real foi cancelada para
  executar esses testes.
- Comparação da suíte geral: 47/54 passam tanto na base publicada anterior como
  na candidata. As mesmas sete falhas preexistentes são dos cenários legados de
  acompanhamento público, cujas fixtures usam o contrato antigo de autorização.
  Logs locais: `build/cancellation-baseline-security.log` e
  `build/cancellation-regression-security.log`. Não foram relaxadas permissões
  para fazer esses cenários passarem; atualizar essa suíte continua pendente.

## Limites e próxima etapa

O bloqueio depende da existência do acompanhamento operacional persistido. A
janela entre iniciar localmente e gravar a primeira telemetria ainda exige uma
reserva de execução diária no servidor. O evento público de início não serve
como trava: atualmente pode permanecer pausado após o encerramento.

Próxima etapa recomendada: separar a execução diária da escala, reservar o início
de forma atômica e registrar pausa/conclusão/cancelamento explícitos; testar
concorrência com cancelamento e retomada. Isso deve também revogar o atendimento
no app do motorista quando a escala for cancelada durante uma sessão local sem
telemetria. Notificações em segundo plano não fazem parte desta entrega.

Publicação e identificação da regra verificada: `build/cancellation-publication.json`.
Backup da fonte anterior: `build/cancellation-live-before.json`. O publicador
confere se a base não mudou antes de substituir a versão ativa.

Hosting publicado e conferido online em 24/10/2026: resposta HTTP 200 e SHA256 do
`main.dart.js` publicado igual ao build local. Sessão administrativa preservada;
Arquivo e cancelamentos → Escalas carregou a atribuição real e seus controles,
sem executar cancelamento ou arquivamento. Evidência: `build/cancelamentos-online.png`.
Regra ativa verificada: `f881dcae-625e-4678-b045-589d57e99e51`.
