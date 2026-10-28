# Credenciais dos motoristas na administração — 28/10/2026

## Operação

Em **Motoristas → Credenciais e QR Code**, o administrador confirma a própria senha. A consulta busca a credencial no servidor, começa com senha e QR ocultos e permite copiar o ID, revelar a senha e reexibir o QR Code. A consulta é encerrada ao sair do aplicativo, trocar a conta ou atingir quatro minutos. A senha administrativa continua sendo validada pelo Firebase e nunca é armazenada nesse cadastro.

**Novos motoristas:** perfil, credencial recuperável, identificação de login e auditoria são gravados atomicamente. As credenciais continuam disponíveis depois de fechar a tela de criação.

**Cadastro antigo com ID e senha conhecidos:** usar Vincular credencial atual. A senha é validada contra a conta exata do motorista em uma sessão Firebase isolada, sem substituir a sessão administrativa. Só depois é guardada na área protegida.

**Cadastro antigo sem senha conhecida ou sem ID atual:** recuperação assistida. O Firebase Authentication não devolve senhas antigas. Não foram extraídas senhas nem redefinidas automaticamente as contas de produção nesta entrega. A recuperação deve ser feita em ambiente confiável por um responsável com acesso administrativo ao projeto Firebase, preservando o UID e conferindo as atribuições; depois a credencial atual pode ser vinculada pela plataforma. Não enviar senhas pelo histórico do projeto ou pelo GitHub.

## Imprimir crachá

Na administração 1.2.6, o botão Imprimir crachá abre uma folha com nome, ID, senha e QR Code. A leitura do cofre é refeita no servidor antes da impressão; pendência de renovação impede gerar o crachá. O navegador permite imprimir ou salvar em PDF, sem trocar a credencial. Veja [a impressão e seus limites](IMPRESSAO-CRACHA-2026-10-28.md).

## Renovação

- O administrador pode manter o ID ou escolher outro no formato RL-XXXXXXXXXXXX e definir/gerar outra senha. A nova senha precisa diferir da anterior.
- Remover a atribuição ativa e resolver execução pendente antes da renovação. Essa restrição evita interromper uma coleta ou deixar sessões operacionais concorrentes.
- A preparação grava um registro pendente no cofre e bloqueia temporariamente o acesso operacional do motorista antes de alterar o Auth. O novo ID fica reservado, sem permitir reutilização por outra conta.
- A senha é alterada e conferida em sessão isolada. Só depois o novo acesso é confirmado no Firestore. O UID e o endereço sintético de autenticação permanecem os mesmos, preservando vínculos e históricos.
- Em caso de resposta perdida, Continuar renovação pendente reutiliza exatamente a credencial já preparada. Não gera outra senha e não descarta a operação silenciosamente.
- Ao concluir, o ID anterior é desativado na resolução de login, a versão do crachá avança e sessões autenticadas antes do marco de renovação deixam de acessar operações. O motorista deve entrar novamente com o crachá atual. A leitura do próprio perfil e histórico não equivale a autorização operacional.
- **Alterar o ID exige GPSColetaRT 1.2.5 ou superior.** O QR continua usando o formato v1, mas o aplicativo atualizado resolve o novo ID para a mesma conta. Uma nova senha invalida o conteúdo de acesso do QR anterior.

## Proteções e limites

O projeto permanece no plano gratuito, sem funções de servidor ou faturamento ativados.

- `credenciais_motoristas/{uid}` guarda a senha recuperável e os dados do crachá; não é o hash de senha do Auth. Por decisão funcional, administradores autorizados podem recuperar esse segredo. A proteção usa regras de acesso, autenticação administrativa recente, consulta pontual no servidor e controles de exposição na interface.
- Moradores, motoristas (inclusive o próprio titular), visitantes e administradores sem autenticação recente não podem ler o cofre. Listagem de cofres e exclusão pelo cliente são negadas.
- `acessos_motoristas/{id}` permite somente leitura pontual de um ID conhecido, inclusive antes do login. Contém apenas endereço **sintético interno** e estado ativo; não contém nome, e-mail pessoal, UID, senha ou QR. Listagem é negada, e somente administração recente escreve. O endereço sintético é o identificador de autenticação, não uma caixa de contato.
- Auditoria registra consulta, vínculo e renovação sem senha, conteúdo do QR ou valores pessoais.
- A senha revelada ou copiada e o QR são credenciais de acesso. Os administradores devem entregá-los apenas ao motorista. A expiração da tela não apaga o conteúdo que o administrador decidiu copiar para a área de transferência.
- Alterações manuais de senha fora desse fluxo podem deixar a credencial guardada desatualizada e exigem recuperação assistida. A área não recupera senhas desconhecidas diretamente do Firebase Auth.

## Validação

- 405 testes Flutter passaram; análise estática sem problemas.
- 117 testes de regras e integração passaram, incluindo a bateria anterior de 104.
- Contrato Auth/Firestore em emuladores locais: senha antiga recusada, sessão anterior impedida de acessar rota, ID novo com mesmo UID e sessão administrativa preservada. Nenhuma conta real ou coleta de produção foi usada no ensaio.
- Testes do serviço exercitam resposta perdida no Auth, falha de commit, retomada idempotente, ID reservado, credencial repetida, bloqueios de atribuição/execução e cadastro confirmado após perda de resposta.
- Interface verificada em tela estreita e com fonte ampliada, senha/QR inicialmente ocultos, encerramento ao sair do aplicativo e comportamento honesto para credenciais antigas ausentes.

Evidências locais: `build/driver-credential-flutter-all.log`, `build/driver-credentials-analyze.log`, `build/driver-credential-security-all.log`, `build/driver-credential-auth-integration.log` e `build/driver-credential-ui-final.log`. Pacotes e recibos de publicação serão registrados após a entrega.

## Regras publicadas

Fonte publicada: `projects/rota-limpa-gps/rulesets/448f58b9-5586-458a-9026-5fa421a91289`; SHA256 `299f59e80f302b9eed66d0e2ed633480d8025e211415048125d8141cbbfbb291`. A base ativa foi conferida antes da publicação e o conteúdo publicado foi verificado após a troca. Recibos locais: `build/driver-credential-live-before.json` e `build/driver-credential-publication.json`.

GPSColetaRT 1.2.5/9 compilado: SHA256 `bd17ecdf3086490451240d36198967814cc68421fb3ddad053a090e886bb8ffb`. Administração compilada da entrada `lib/main_admin.dart`. GPSColetaRT 1.2.5/9 instalado no MuMu por atualização, preservando os dados. Administração publicada e versão online 1.2.5/9 conferida; o SHA256 de main.dart.js online correspondeu ao local: `4b245dad6b0d4a00f09157ac792cf947fe458f67482bbc2865a82861bf981c8b`. Recibos: `build/driver-credential-device-version.log` e `build/driver-credential-hosting-verification.json`. A atualização das fontes é destinada à main, e os APKs ficam nos anexos da versão v1.2.5 no GitHub.
