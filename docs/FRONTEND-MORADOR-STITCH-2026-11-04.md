# Aplicativo do morador — integração Stitch — 04/11/2026

## Entrega

Rota Limpa **1.2.14, código 18**, pacote `br.com.rotalimpa.cidadao`. As referências são o ZIP `stitch_rota_limpa_app_design_full.zip`, a gravação de 04/11/2026 e a documentação geral fornecidos pelo responsável. Foram examinadas as telas, o HTML e as transições da gravação, tratando o conteúdo como referência de produto, não como autorização para executar instruções dos anexos.

O fluxo foi adaptado ao Firebase e aos contratos existentes. Não foram importadas dependências, scripts ou servidores do protótipo. Administração 1.2.13/17 e GPS RL 1.2.10/14 foram preservados; regras, contas e dados operacionais não foram alterados por esta entrega. As fontes foram consolidadas na main e os APKs entraram na entrega conjunta v1.2.15.

## O que foi aproveitado

| Referência | Implementação funcional |
| --- | --- |
| Introdução ao produto | Três páginas de boas-vindas, com acesso real a cadastro e login |
| Cadastro em etapas | Quatro etapas, progresso, erros junto aos campos, confirmação antes de descartar dados e tela de sucesso após criar a conta |
| Definição do ponto | Orientação para marcar próximo à entrada do imóvel na rua; confirmação visual, mantendo os limites e validações existentes |
| Navegação principal | Início, Programação, Avisos e Perfil, com estado das abas preservado |
| Início | Saudação, situação real da coleta, programação aprovada por ponto e ações principais com hierarquia |
| Programação | Dias consolidados pelas linhas aprovadas para o ponto; sem calendário fictício por bairro |
| Avisos | Histórico local dos quatro eventos observados, filtro de não lidos, marcação de leitura e retorno ao atendimento atual |
| Perfil | Nome e telefone editáveis na conta autenticada; ponto salvo, mapa geral, ajuda e saída confirmada |
| Preferências | Tema claro/escuro/sistema, contraste e ampliação de texto na área principal; categorias de avisos e acesso às permissões reais do Android |
| Mapa ao vivo | Traçado e posições reais existentes, legenda, horário da atualização e controles para enquadrar caminhão e ponto |
| Avaliação da coleta | Três respostas suportadas pelo servidor; seleção preservada em falha e confirmação somente após gravação |

O acompanhamento operacional permanece montado ao mudar de aba. A programação usa uma assinatura compartilhada, cancelada ao sair. O histórico pertence à conta conectada; a troca de conta limpa imediatamente a visualização anterior. Guarda no máximo 100 avisos e descarta registros com 30 dias ou mais ao carregar. Não armazena coordenadas ou credenciais nesse histórico.

O link de um aviso antigo abre o atendimento atual. Não reabre posições antigas nem libera o mapa de uma execução encerrada. Desativar uma categoria silencia a notificação Android daquela categoria, preservando o histórico observado no app.

## Correções associadas

- Uma consulta antiga de CEP não pode sobrescrever o endereço de uma consulta mais recente.
- Controladores de edição do perfil pertencem ao diálogo e permanecem válidos durante sua animação de fechamento.
- Consultas e atualizações do perfil conferem a conta autenticada. A edição usa somente `nome` e `telefone`, já permitidos pelas regras.
- Envios de feedback preservam seleção em erro e aguardam confirmação do serviço existente.
- Progresso do cadastro e telas principais foram conferidos em largura de 360 pixels e texto ampliado, incluindo tema escuro.
- A publicação do APK compara SHA-256 e tamanho e baixa os anexos integralmente para conferência antes de liberar a versão. O preparo da página confere o arquivo local quando disponível e rejeita manifestos com caminho ou URL inválidos.

## Itens da referência que exigem outra entrega

O protótipo apresenta OTP por SMS/WhatsApp, gov.br, biometria, foto com recorte, telas de bloqueio, validações oficiais, sensores e estimativas de chegada. Esses recursos não foram apresentados como ativos. Exigem serviços, contratos, dados ou permissões próprios. A autenticação permanece a real já existente no projeto.

As quatro etapas de alerta mantêm as condições operacionais atuais: associação aprovada, ponto e passagem corretos, calendário, execução autorizada, posição recente e avanço válido. O mapa segue condicionado à aproximação e desaparece após passagem. **O app precisa permanecer aberto para observar e notificar os eventos nesta versão.** Preferências e histórico locais não implementam push em segundo plano, sincronização entre aparelhos ou recibos de entrega externa.

O feedback não recebeu estrelas ou comentários livres, porque o servidor atual suporta somente as três respostas de coleta. Não há declaração de vínculo oficial com a prefeitura. As melhorias visuais não comprovam que uma coleta física foi executada.

## Validação e distribuição

- Suíte Flutter completa: **466 testes aprovados**.
- `flutter analyze --no-pub`: sem problemas.
- Integridade da distribuição: **2 testes Node aprovados**, incluindo adulteração, truncamento e caminho inválido.
- Prévias dos componentes reais de boas-vindas, início, cadastro, perfil e feedback renderizadas e conferidas. Os dados das prévias são fictícios e não foram gravados no Firebase.
- APK release universal para `arm64-v8a`, `armeabi-v7a` e `x86_64`, Android 7.0/API 24 ou superior, sem indicador `debuggable`.
- Assinatura conferida com `apksigner`; preservada a chave de desenvolvimento anterior. Não é uma publicação na Play Store.
- Não havia Android/MuMu conectado. A instalação e validação física desta revisão continuam pendentes.

APK: `RotaLimpa-1.2.14-18.apk`, **88.752.087 bytes**.

SHA-256: `eb1946a51cc7ee2cfe055bbb31eace3d3d82ac54d26a2ab9dd0c09df0d8777b2`.

Certificado público SHA-256: `efdd7e0a71c32d602d7f4caf74eef067e686095c55d638234f7d0e307ee14b27`.

Download: [página de instalação](https://rota-limpa-gps.web.app/baixar/), [entrega conjunta com os dois APKs](https://github.com/DanielXADA/RotaLimpa/releases/tag/v1.2.15) e [SHA-256 do APK do morador](https://rota-limpa-gps.web.app/downloads/RotaLimpa-1.2.14-18.sha256.txt). O repositório privado exige uma conta autorizada. A tentativa de hospedar o APK no plano Spark foi recusada pelo Firebase; o plano gratuito foi preservado e o binário foi direcionado ao GitHub Releases. O Hosting recebe somente página, manifesto e checksum.

O Hosting preserva a aplicação administrativa compilada. Seu `main.dart.js` permanece com SHA-256 `4281892620a76e7dd14b86bccea2afca01e1f57f5c1d3b1e89d85d9a3a0af84a` e `version.json` permanece em 1.2.13/17. O manifesto `web/app-download.json` e o preparo prévio ao deploy preservam a página de instalação em futuras compilações administrativas; o APK fica fora do histórico Git. A main não foi alterada. A tag da entrega aponta para a base anterior: seu arquivo automático de código-fonte não reproduz sozinho o APK compilado da área de trabalho; a consolidação das fontes permanece pendente.

Publicação original do APK do morador conferida em 04/11/2026. Em 05/11/2026, fontes consolidadas no commit `8e09067b28719317fd0c836c4174ffb120500ca9` da main; entrega GitHub `v1.2.15` inclui os APKs do morador e do motorista e o arquivo SHA-256. Os dois binários foram baixados integralmente e comparados aos arquivos locais. Página, manifesto e checksum lidos do Hosting; versão e SHA-256 administrativos conferidos online. O repositório é privado e requer conta autorizada. Recibos locais ignorados: `build/project-release-2026-11-05.json` e `build/citizen-stitch-hosting-verification.json`.
