# Lixeira administrativa — 28/10/2026

“Arquivo e cancelamentos” passou a se chamar **Lixeira**. A administração web 1.2.9/13 acrescenta o fluxo **Excluir → Lixeira → Restaurar ou Excluir definitivamente**. Esta entrega permanece sem commit/push na main; o APK GPS RL continua 1.2.8/12.

## Onde operar

- Motoristas e caminhões: botão **Excluir** no cartão do cadastro.
- Escalas: botão **Excluir** na própria escala. Uma oferta/escala ativa é cancelada primeiro, liberando a atribuição; coleta em andamento ou pausada bloqueia a ação.
- Percursos: menu **Ações do percurso → Excluir — enviar à Lixeira**.
- Lixeira: categorias Caminhões, Motoristas, Percursos, Escalas e Cronogramas. Abre em **Na Lixeira**; a consulta **Em uso** também permite retirar cronogramas antigos.
- Terminais, linhas, planos imutáveis, moradores, auditorias e históricos globais não ganharam exclusão por essa tela.

Registros arquivados anteriormente aparecem na Lixeira sem migração de dados. Não há esvaziamento automático. A primeira exclusão continua usando o campo `arquivado` e preserva o cadastro para recuperação.

## Recuperação

**Restaurar** não publica cronograma, não libera percurso e não ativa escala. Escalas administrativas retornam como rascunho; ofertas retornam canceladas, conservando a atribuição histórica. Uma escala cancelada pode gerar **Preparar nova versão**, com os cadastros ainda disponíveis no catálogo.

Rascunhos incompletos podem ir à Lixeira e ser restaurados sem revalidar motoristas ou veículos já removidos. A ativação continua exigindo todas as validações normais. Uma renovação de credencial pendente e o vínculo de um caminhão a um aparelho precisam ser resolvidos antes de retirar esses cadastros de uso.

## Exclusão definitiva

Exige o nome exato do registro e a senha administrativa no mesmo diálogo. O servidor exige autenticação recente, cadastro já arquivado e um diário de exclusão válido. Remover o cadastro e concluir o diário ocorre atomicamente. Clientes não podem apagar registros ativos diretamente.

- Dependências em escalas e linhas bloqueiam a remoção de motoristas, caminhões e percursos até a revisão desses vínculos.
- Escalas removidas definitivamente também perdem rotas e controle subordinados, após confirmação de encerramento.
- Caminhões têm vínculos de aparelhos já revogados, controle concluído e reserva vazia removidos.
- Percursos têm testes subordinados pausados/concluídos removidos. Simulação em andamento impede a conclusão.
- Motoristas perdem o login, credencial, aliases, preferências e histórico pessoal subordinado. Históricos operacionais globais e auditorias são mantidos.
- Um cadastro em exclusão definitiva fica bloqueado para edição e restauração. O diário `exclusoes_administrativas` guarda somente identificadores, fase, autor e horários; `exclusoes_aliases` auxilia a limpeza segura dos IDs antigos, sem senhas.

No plano gratuito, o login é removido por uma sessão secundária isolada do Firebase Auth, usando a credencial já protegida no cofre. O UID e a ausência de privilégios administrativos são conferidos antes de excluir; a conta administrativa conectada é preservada. Contas antigas sem credencial utilizável exigem recuperação assistida antes de iniciar essa remoção.

As fases permitem retomar falhas depois da confirmação do Auth sem tentar excluir o mesmo login novamente. Se a conexão cair entre o Auth excluir o login e o diário registrar essa confirmação, a interface não presume sucesso: mantém a exclusão pendente, impede restauração e pede conclusão assistida. Não foi adicionado servidor privilegiado, chave administrativa ao frontend ou serviço pago.

## Validação

Testes cobrem exclusão física, retomada, proteção de cidadãos/administradores, aliases, concorrência com restauração, contas antigas e confirmação pelo nome. O fluxo com Auth e Firestore emulados verificou que o motorista deixa de autenticar e o administrador continua conectado. A avaliação de reservas semanais reutiliza os mapas já lidos, preservando os três bloqueios e a validação de sete dias dentro do limite das regras.

A interface foi conferida também em 360×640 com fonte ampliada. A prévia local em `build/admin-trash-preview/lixeira.png` usa componentes reais com dados fictícios; não mostra uma exclusão de produção. Nenhum cadastro real foi criado ou excluído para testar esta funcionalidade.

Evidências: `build/admin-trash-*.log`, `build/admin-trash-publication.json` e `build/admin-trash-hosting-verification.json`.

Resultado final: **427 testes Flutter e 143 testes de segurança/integração aprovados**, análise estática sem problemas. Administração 1.2.9/13 publicada e conferida online pelo conteúdo compilado (SHA256 `5e87abd3ad325bb4bbacbc3fc2961e823922f8338a66483685c37b553675e1dd`). Regras publicadas e verificadas em `projects/rota-limpa-gps/rulesets/3f461727-8410-454e-9d78-ad74ac93d197`, SHA256 `c9cc25cd31df26c68972292a9c0c0edee10f1a495dafec196ac18d56bea32794`.

Na entrega inicial, a main local e remota foram preservadas em `d48694b4e37775b12756a7378f61ae7464fc1c85`. Posteriormente, o responsável autorizou consolidar as alterações recentes na main. Nenhum APK foi recompilado ou instalado nesta entrega administrativa.
