# Gestão administrativa com confirmação — 07/10/2026

A confirmação usa a senha da conta administrativa conectada, validada diretamente pelo Firebase Authentication. A senha não é enviada ao Firestore, armazenada em arquivo ou registrada na auditoria. O projeto continua sem exigir Blaze.

## Controles preparados

- Veículos: criar e editar placa/modelo/capacidade; arquivar e restaurar. O nome existente permanece protegido porque identifica a telemetria.
- Motoristas: criar conta interna usando uma instância secundária do Firebase Auth, preservando a sessão administrativa; editar nome/telefone; arquivar para desativar e restaurar. E-mail e identidade de contas existentes não são alterados somente pelo Firestore.
- Escalas: criar/editar rascunhos; preparar nova versão de uma escala ativa; confirmar ativação ou correção de atribuição; cancelar quando não existe acompanhamento em andamento; arquivar/restaurar sem ativar automaticamente.
- Percursos: desenhar ou preparar nova versão pelo editor existente, revisar/liberar, arquivar/restaurar. A restauração exige nova liberação. A alteração no mapa continua criando outro documento e preserva o original.
- Cronogramas: criar/editar rascunhos, confirmar publicação, alteração de publicação existente ou retirada, arquivar/restaurar sem republicar automaticamente.
- Auditoria: arquivamentos, restaurações, cancelamentos, liberações, atribuições e publicações ficam no mesmo procedimento transacional da alteração. Os registros contêm UID administrativo, coleção, identificador do recurso, ação, nomes dos campos e data; não contêm senha, CPF, localização ou cópia dos dados pessoais.

Os controles ficam em **Gerenciar cadastros e remoções**, nos módulos operacionais e nas Configurações. A remoção é reversível e conserva o histórico. Cadastros ligados a escala ativa precisam ter sua escala cancelada/substituída antes; acompanhamento em andamento também bloqueia a remoção. Para percursos, o bloqueio de acompanhamento é conservador: qualquer acompanhamento em andamento impede arquivamento nessa primeira versão.

## Proteção no servidor e ativação pendente

A interface solicita senha a cada ação sensível. As regras verificam a claim administrativa e `auth_time` validado pelo Firebase, dentro de cinco minutos. Esse limite é uma janela de autenticação recente; não é uma assinatura individual de cada ação. Rascunhos e metadados permitidos podem ser alterados sem nova senha. Clientes não podem criar privilégios administrativos, apagar definitivamente os cadastros gerenciados ou alterar a auditoria.

**Publicação concluída em 07/10/2026:** versão ativa `projects/rota-limpa-gps/rulesets/1aa5d4c5-841f-49b2-824b-9221708f2229`. O script confirmou a versão ativa e gravou o marcador de proteção com sucesso. A interface consulta `configuracao_administrativa/seguranca` no servidor e exige `versao: 1` antes da reautenticação e da alteração sensível. Sem proteção publicada, a ação permanece bloqueada. Nenhuma conta ou escala real foi alterada nesta implementação.

`firestore.admin-security.rules` é a versão candidata local, que inclui também funcionalidades futuras existentes em `firestore.rules`. **Não publicar esse arquivo inteiro sobre as regras de produção.**

`scripts/prepare_admin_security.py` aplica somente as mudanças administrativas a uma fonte conhecida e interrompe se o formato esperado tiver mudado. `scripts/publish_admin_security.py` obtém as regras realmente ativas, salva fonte/candidato e identidade da versão para revisão, e preserva os demais blocos. Não acrescenta o acompanhamento público futuro que ainda está pendente.

No Cloud Shell autorizado, colocar os dois arquivos na mesma pasta e executar primeiro:

```text
python3 publish_admin_security.py
```

Conferir o candidato e sua diferença com a fonte de produção. Somente depois da autorização específica para esta etapa:

```text
python3 publish_admin_security.py --publish
```

O script usa o token da sessão Google somente em memória, publica a versão, confere a versão efetivamente ativa e grava o marcador com a credencial Google confiável. As regras negam a gravação desse marcador pelos aplicativos, inclusive pela conta administrativa do frontend. Se a gravação final do marcador falhar, os controles permanecem bloqueados; revisar a publicação efetiva antes de nova tentativa. O script interrompe se já encontrar a proteção, para evitar reaplicar alterações sem revisão.

A autorização anterior do Cloud Shell era para as regras do teste de proximidade. A publicação da proteção administrativa foi autorizada separadamente e concluída. Não contornar a restrição de automação do navegador usando outra superfície.

## Verificação

- Análise Flutter sem erros; regressão completa com 215 testes aprovada antes das últimas extensões de auditoria.
- 19 testes direcionados de operação, arquivamento e interface aprovados após a extensão da auditoria, incluindo edição de rascunhos, preservação da escala ativa e bloqueio de motorista/percurso arquivado.
- 54 testes de regressão das regras aprovados no candidato, preservando telemetria, cadastro de cidadão e teste de proximidade; 10 testes específicos da proteção administrativa aprovados, incluindo tokens antigos/ausentes/futuros, conta desativada, exclusão definitiva e auditoria sem senha.
- Web compilada; navegador autenticado e publicação em produção ainda precisam de validação após ativação.
- Criação de conta real de motorista não foi executada durante os testes: depende da publicação, da senha inserida pelo administrador e da validação na plataforma.

O emulador Java precisa de `-Duser.language=en` e `-Duser.country=US`: nessa máquina sua validação em `pt_BR` não encontra o pacote de mensagens. Esse ajuste é somente do processo de testes e não muda o idioma do Windows.

Atualização de compilação: web final gerada e disponível no servidor local 127.0.0.1:8090. APK interno do caminhão gerado com sucesso (57,2 MB), entregue em D:\Desenvolvimento\entregas\rotalimpa\rotalimpa-caminhao-interno.apk. A assinatura atual é a de testes já utilizada no projeto. Nenhuma instalação automática no equipamento foi realizada nesta etapa.

O usuário autorizou a publicação da proteção administrativa. Ao abrir a sessão integrada do Cloud Shell, o Google pediu acesso às credenciais para chamadas atuais e futuras. A revisão automática recusou o clique porque essa permissão é mais ampla que a autorização somente para a publicação. Foi solicitada aprovação específica dessa permissão; a publicação permanece pendente e os controles sensíveis continuam bloqueados. A aba do Firebase foi preservada para retomar a partir dessa autorização, sem contornar o bloqueio.


Conclusão: após o usuário conceder a permissão do Cloud Shell e executar os comandos já preparados, a proteção foi publicada a partir da versão ff7649f7-85f8-4781-b0a5-e9e12758bcde. SHA256 do candidato efetivamente publicado: bc9546fc0c9153cad95fb0ffbc27d1cb924c633ad4d125993e8ac159c70d4d0b. A mensagem final do script somente é emitida após conferir a versão ativa e receber sucesso na gravação do marcador versao=1. O bloqueio anterior da autorização foi resolvido; a validação interativa por senha e a criação de conta real continuam pendentes.
