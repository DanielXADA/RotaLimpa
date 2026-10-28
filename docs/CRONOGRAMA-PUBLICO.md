# Cronograma público — 05/10/2026

> Registro histórico. Desde a consolidação de 24/10/2026, o calendário oficial do morador usa exclusivamente os atendimentos aprovados para seu ponto. O cadastro descrito abaixo permanece como Referências por bairro, acessível pela página Programação por ponto; publicar uma referência não habilita atendimento nem alertas. Consulte PROGRAMACAO-POR-PONTO.md.

## Implementação preparada

A administração dispõe da aba Cronogramas para cadastrar bairro, dias da semana e período, salvar rascunhos, publicar e retirar publicações. O cidadão consulta somente registros publicados em cronogramas_publicos. Erros de acesso ou conexão aparecem como erro com retentativa, sem simular ausência de programação.

Cada documento contém apenas municipioId (1501402), bairro, diasSemana (segunda=1 a domingo=7), periodo, publicado e atualizadoEm. Os períodos aceitos são Manhã, Tarde, Noite e Horário variável. Não são publicados motorista, e-mail, posição GPS ou dados privados de escala. A administração exige a claim admin=true emitida por um ambiente confiável; informar um e-mail ou alterar o perfil não concede esse acesso.

## Validação

- 153 testes Flutter aprovados e análise sem avisos.
- 42 testes de regras Firestore aprovados no emulador, incluindo bloqueio de rascunhos, escritas de cidadãos e campos privados.
- Administração web e APK independente do cidadão compilados.

## Estado de ativação

As novas regras estão preparadas no arquivo local firestore.rules, sem publicação em produção nesta etapa. Nenhum cronograma real foi criado. O novo APK foi preparado em D:\Desenvolvimento\entregas\rotalimpa\rotalimpa-cidadao-debug.apk e ainda não substituiu a versão instalada.

O e-mail administrativo indicado ainda não estava cadastrado no Firebase Authentication na conferência. O formulário de cadastro foi aberto com esse e-mail preenchido; a senha e o envio devem ser concluídos pelo usuário. Nenhuma senha foi solicitada no chat e nenhuma permissão administrativa foi concedida.

## Pendências para ativação

1. Concluir o cadastro da conta administrativa.
2. Conceder e verificar a claim administrativa pelo Firebase Admin SDK em ambiente autenticado, preservando outras claims.
3. Comparar as regras de produção com a versão local e publicar as alterações validadas.
4. Validar login administrativo, criação de rascunho, publicação e retirada pelo painel.
5. Instalar a atualização do cidadão preservando a sessão e conferir a leitura real.

São Brás foi informado como terça, quinta e sábado, com horário dependente dos bairros anteriores. A opção Horário variável está disponível, mas nenhum registro foi publicado automaticamente. Uma previsão de chegada requer a sequência real e acompanhamento da operação.
## Conferência da conta administrativa

Conta criada pelo usuário e confirmada em 05/10/2026: edu.ardocastro2705@gmail.com, UID 7vlNtnxQbZRCVFtWfKbUqQnJvHS2, ativa, sem claim administrativa. Cloud Shell oficial autenticado preparado com Firebase Admin SDK em ambiente isolado. Consulta de leitura confirmou adminAtual=false.

Procedimento local tool/autorizar-administrador.py preparado e sintaxe conferida; preserva outras claims e consulta por padrão. A concessão administrativa ainda não foi executada: aguarda confirmação específica por ampliar acesso a dados operacionais. Regras e cronogramas de produção permanecem pendentes.
## Autorização concluída

Em 05/10/2026, após autorização explícita do usuário, o procedimento foi executado no Cloud Shell oficial para a conta e UID conferidos. A claim admin=true foi aplicada preservando as demais claims e confirmada por nova leitura do Firebase Authentication. Não foi criada chave de serviço nem modificada senha. A validação de login no painel e a ativação das novas regras de cronograma continuam pendentes.
## Correção do login Web local — 05/10/2026

O erro requests-from-referer-http://127.0.0.1:8090-are-blocked foi causado pela chave Web ainda limitada a flutlab.io e preview.flutlab.io. A correspondência com a chave usada pelo aplicativo foi confirmada antes da alteração.

Adicionados somente http://127.0.0.1:8090/* e http://localhost:8090/* à lista de referenciadores permitidos. Entradas anteriores e restrições de APIs preservadas. Nenhuma senha, conta, claim ou regra Firestore foi modificada por esta correção.

Verificação sem credenciais: ambos os endereços locais retornam MISSING_EMAIL, indicando que a requisição alcança a validação de autenticação; um referenciador externo de teste continua bloqueado. Login real ainda depende da nova tentativa do usuário.
## Ativação em produção e validação no cidadão — 05/10/2026

Regras de produção comparadas com a versão anterior esperada por hash normalizado (4c74b4bc8faf2a9d19549a772a2d3d9d2be254e997e1c4e0d792370bb048d5e0). Cópia anterior preservada no Cloud Shell em rotalimpa-regras-anteriores.json. Única alteração: inclusão do bloco cronogramas_publicos, sem modificar a proteção operacional existente.

Publicação confirmada pela API oficial: projects/rota-limpa-gps/rulesets/e3b6b216-6c15-40d1-abc7-34d396139b04. Versão anterior: projects/rota-limpa-gps/rulesets/963b9bcb-3a8a-4ee3-91cf-e12fb9dc7127. A referência anterior permite reversão sem excluir dados.

Publicado cronogramas_publicos/sao_bras com municipioId=1501402, bairro=São Brás, diasSemana=[2,4,6], periodo=Horário variável, publicado=true e atualizadoEm no servidor. Base: dias informados pelo usuário e horário dependente dos bairros anteriores. Não foi publicada previsão de chegada ou localização de caminhão.

APK atualizado do cidadão instalado no MuMu com substituição preservando dados. Sessão existente preservada. Acesso pelo botão Consultar Cronograma Semanal confirmou leitura real do Firebase: São Brás, Terça • Quinta • Sábado, Horário variável. Evidências: D:\Desenvolvimento\temporarios\cidadao-cronograma-publicado.xml e .png.

O cadastro e a autorização administrativa estão concluídos. Ainda falta validar entrada real dessa conta no painel e as ações de rascunho/publicação/retirada pela interface. O primeiro cronograma foi publicado pelo ambiente confiável do Google. A vinculação do bairro ao perfil para atualizar o resumo Minha Coleta continua pendente; o cronograma acessível pelo botão já usa dados reais.
## Validação real pela interface administrativa — 05/10/2026

Login realizado pelo usuário no navegador do chat. Confirmadas abas Veículos, Escalas, Percursos e Cronogramas e consulta autorizada do Caminhão 05. Aba Cronogramas carregou São Brás publicado sem erro de permissão.

Formulário vazio rejeitado com Informe bairro, dias válidos e período de coleta. Criado pela interface o registro TESTE DE VALIDAÇÃO — sem coleta real, terça e horário variável, como rascunho. Confirmado oculto no cidadão. Publicação pelo botão Publicar fez o registro aparecer automaticamente no aplicativo do cidadão. Retirar publicação fez o teste desaparecer automaticamente, mantendo São Brás publicado.

Estado final: teste preservado como rascunho identificado, sem exibição pública; cronograma real e conta do cidadão preservados. Não houve exclusão permanente, alteração de senha ou nova concessão de permissões nesta validação.

Evidências em D:\Desenvolvimento\temporarios: validacao-rascunho.xml, validacao-publicacao.xml/png e validacao-retirada.xml/png. Evidência administrativa: C:\Users\edwar\.codex\visualizations\2026\10\02\01a0fe67-3e02-7660-bdec-9d7a143c5b92\painel-cronogramas-validado.png.

Esta validação conclui a pendência de login administrativo e ações de rascunho/publicação/retirada pela interface. Próxima etapa: vínculo de bairro/região do cidadão ao resumo Minha Coleta.
