# Escala do motorista — 04/10/2026

## Modelo de operação

O login identifica o motorista. A escala indica o dia, turno e caminhão designado. Bairros são etapas ordenadas de atendimento, com percursos e históricos próprios. Um caminhão pode atender vários bairros na mesma escala; o motorista não representa um bairro.

## Primeira implementação

A entrada do motorista agora abre “Minha escala”, sem iniciar GPS ou escolher automaticamente um bairro. Mostra caminhão, motorista, turno e etapas. Cada etapa abre o mapa já existente; ao retornar, a escala é consultada novamente. Em dia sem coleta, oferece consulta à semana.

Cadastros existentes são apresentados como escalas de uma etapa. Não são agrupados só por terem o mesmo caminhão. Para um agrupamento explícito, as rotas podem conter escalaId comum e ordemEtapa inteira começando em 1. O app rejeita lacunas, ordem repetida, veículos ou turnos incompatíveis e etapas indisponíveis dentro de uma escala do dia. Essas informações de agrupamento não alteram a identidade da sessão antiga.

São Brás permanece o único atendimento atualmente atribuído à conta, com terça, quinta e sábado. Pedreira → Marco → Canudos continua como referência simulada, sem cadastramento operacional automático.

## Limites e próximas mudanças

Esta é uma camada de compatibilidade sobre os documentos de rotas atuais. Ainda não existe cadastro administrativo separado de escalas, veículos e percursos. A consulta e as regras atuais continuam vinculadas ao e-mail; atribuição completa por UID deve ser migrada em conjunto com essa estrutura.

A sequência é exibida, mas ainda não há conclusão única da escala, progresso agregado ou avanço automático entre bairros. As sessões, finalização e históricos continuam por etapa. Cada mapa mantém as proteções já existentes de identidade, calendário, sincronização e encerramento.

A estrutura definitiva deverá separar:
- Percurso de bairro: geometria e restrições, reutilizável.
- Escala: identificador, motoristaUid, veiculoId, data/recorrência, turno, etapas ordenadas.
- Execução diária: identificador próprio, snapshot da escala, início, conclusão e progresso por etapa.

Trocar motorista ou caminhão deverá afetar escalas futuras; execuções iniciadas deverão preservar o responsável e veículo originais. Não editar a atribuição de uma coleta em andamento para simular uma troca de equipe.

## Validação

Testes cobrem múltiplos bairros ordenados, isolamento por conta/UID e dia, cadastro antigo, sequência inválida, veículos incompatíveis e tela de entrada. 111 testes passaram na suíte completa; análise estática sem problemas. APK compilado e instalado no MuMu, mantendo os dados. A conta existente abriu Minha escala e mostrou ausência de atendimento no domingo, conforme o calendário. O botão da semana exibiu somente São Brás, terça/quinta/sábado, Caminhão 05 e horário variável. Não foi iniciada ou encerrada coleta real. Prova da entrada: D:\Desenvolvimento\temporarios\rotalimpa-escala.png.


## Atualização posterior — 04/10/2026
A separação de escalas, veículos e percursos foi implantada para São Brás, incluindo leitura por UID, regras e novos campos de autoria dos documentos operacionais. O desenho anterior baseado em agrupamento das rotas permanece somente para compatibilidade das contas não migradas. Consulte ESCALA-UID-VALIDACAO.md para o resultado e os limites atuais.
