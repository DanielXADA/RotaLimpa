# Progresso da escala — 04/10/2026

A entrada Minha escala exibe o progresso de cada bairro e a quantidade de atendimentos encerrados no dia. A barra representa atendimentos encerrados, não a cobertura média dos percursos. Um encerramento parcial conta como atendimento encerrado e continua identificado como parcial.

## Fonte e limites

- Dados locais deste aparelho, separados por UID e rota; sem consulta adicional de pontos GPS ou escrita no Firebase.
- Sessões atuais e arquivos de operações confirmadas são consultados em uma única transação de leitura SQLite.
- O dia é o dia civil local do início da operação. Arquivos de outros dias não entram na escala de hoje.
- Se houver nova operação no mesmo bairro e dia, prevalece a mais recente.
- Encerramento aguardando confirmação não conta como encerrado, mesmo com progresso de 100%.
- Coletas anteriores ainda abertas ficam acessíveis mesmo em dias sem escala.
- Dados incompatíveis exigem revisão; falhas de leitura mostram progresso indisponível, sem inventar zero.
- Não há encerramento automático da escala nem consolidação entre aparelhos. Essas funções continuam pendentes.
- Pedreira, Marco e Canudos permanecem referência de planejamento; nenhum novo bairro foi atribuído em produção.

## Validação

126 testes Flutter aprovados e análise estática sem problemas. Dez novos testes cobrem encerramento parcial, confirmação pendente, separação de dias, reabertura, incompatibilidade, falha de armazenamento, isolamento por UID, arquivo local e apresentação em tela pequena. A validação encontrou e corrigiu excesso de conteúdo na tela com muitas pendências.

As regras do Firebase não foram alteradas nesta etapa. Os 40 testes de regras da etapa anterior não foram repetidos, pois não houve mudança no acesso remoto.

Backup anterior: D:\Desenvolvimento\backups\progresso-escala-2026-10-04.
Registros da validação: D:\Desenvolvimento\temporarios\progresso-escala-testes.log e progresso-escala-build.log.

## Instalação e conferência no MuMu

APK normal atualizado com instalação preservando dados. Login preservado: consulta semanal exibiu São Brás com terça, quinta e sábado. Em 04/10/2026, domingo, a entrada informou corretamente nenhuma escala para hoje. Nenhuma coleta real foi iniciada ou encerrada. A apresentação de progresso parcial e muitas pendências foi validada em testes de tela isolados, não mediante alteração de dados de produção.
