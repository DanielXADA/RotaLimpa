# Impressão de crachá do motorista — 28/10/2026

Na plataforma web, abrir **Motoristas → Credenciais e QR Code**, confirmar o acesso administrativo e selecionar **Imprimir crachá**. O navegador permite escolher a impressora ou Salvar como PDF. Para manter o tamanho, usar papel A4 e escala 100%; a folha tem uma credencial vertical com borda de recorte.

O crachá contém nome do motorista, ID, senha, QR Code e versão da credencial. A identidade usa azul-marinho e verde do app; o QR é vetorial em preto e branco com margem de leitura. Não é necessário exibir a senha na tela antes de pedir a impressão. O crachá deve ser entregue somente ao motorista.

## Funcionamento e limites

- O pedido relê a credencial no servidor, sob as mesmas regras administrativas recentes do cofre; essa leitura é auditada como consulta. Uma renovação pendente ou credencial ausente impede a impressão.
- A impressão não altera a senha, o ID, o QR ou as atribuições. Cancelar o diálogo é normal; o sistema não presume que uma folha foi efetivamente impressa.
- O documento é montado localmente em um frame temporário, sem serviço externo, armazenamento no navegador, senha em URL ou nome do motorista no título da página.
- O frame não permite scripts. Seu conteúdo é limpo após o evento de término/cancelamento do navegador, erro, saída da página ou prazo de cinco minutos. O arquivo PDF salvo ou a folha que o usuário escolheu imprimir ficam fora da plataforma, assim como um crachá físico.
- O nome é escapado como texto; ID e senha passam pela validação do formato. O documento não imprime UID ou e-mail de contato.
- A opção é da administração web. Aplicativos Android não receberam versão nova nesta etapa: GPSColetaRT permanece 1.2.5/9 e Rota Limpa 1.2.4/8.
- Credenciais antigas ainda não guardadas precisam ser vinculadas ou recuperadas de forma assistida antes da impressão.

## Validação

- Suíte completa Flutter: 412 testes aprovados; análise estática sem problemas.
- Quatro testes JavaScript: limpeza ao concluir/cancelar, exclusão de pedidos concorrentes, erro do navegador e remoção ao expirar/sair da página.
- Interface: releitura da senha atual antes de gerar o documento, bloqueio de renovação concorrente e mensagem própria para falha de impressão.
- Conferência visual no navegador e em PDF A4 com uma página. Apenas dados fictícios foram usados; nenhuma credencial de produção foi impressa ou enviada a uma impressora.
- O teste em navegador usou um substituto do método nativo de impressão para conferir conteúdo e limpeza do frame, sem executar um trabalho físico. O layout impresso foi gerado pelo renderizador PDF do navegador e revisado em PNG.

Evidências locais em `build/driver-badge-*.log` e `build/driver-badge-preview/`. Regras e estrutura do Firebase Auth permaneceram inalteradas; o plano gratuito foi mantido.

## Publicação

Administração 1.2.6/10 publicada em https://rota-limpa-gps.web.app/ e conferida por leitura pública. O índice inclui o auxiliar de impressão; os arquivos online correspondem aos compilados locais, ambos com `Cache-Control: no-cache`.

- `main.dart.js`: SHA256 `b033be104c4171c3e9ec763c5ef47e535ea91198f2047ee6c8fbf37f197e59e0`.
- `driver-badge-print.js`: SHA256 `ae2144155a0d7250cd3c5655dd87728c15ba39e7baa0c4b501ca4bb5bdee3d6f`.

Recibo local: `build/driver-badge-hosting-verification.json`.
