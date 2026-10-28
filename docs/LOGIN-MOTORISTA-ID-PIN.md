> Atualização de 28/10/2026: este documento descreve o login original. Para consulta persistente de senha/QR, alteração de ID e renovação protegida, veja [Credenciais dos motoristas](CREDENCIAIS-MOTORISTAS-2026-10-28.md). A senha não fica no perfil comum; o novo fluxo usa uma área administrativa separada.

# GPSColetaRT — acesso e escala

Novos motoristas recebem ID aleatório RL- seguido de 12 caracteres hexadecimais. O administrador informa um PIN individual de 8 a 12 dígitos. As credenciais aparecem após salvar, para entrega ao motorista. O PIN é verificado pelo Firebase Auth; não é armazenado no documento do cadastro. O e-mail de contato é separado do identificador interno de autenticação. Não há pesquisa pública de contas ou acesso apenas por ID.

Contas antigas continuam usando e-mail e senha. Não houve migração de contas existentes, alteração de regras ou ativação de escalas nesta implementação. O PIN de uma conta nova não pode ser recuperado no cadastro. A recuperação deve ser assistida pela administração; o e-mail interno não recebe mensagens.

Fluxo: cadastrar motorista; vincular motorista e veículo ao terminal; cadastrar linha com um ou mais percursos em sequência; preparar escala com motorista, caminhão, linha e calendário; confirmar a ativação com senha administrativa; entrar no GPSColetaRT. A tela Minha escala apresenta os percursos do dia, em ordem. Sem escala, mostra uma mensagem em vez de um percurso demonstrativo.

A estrutura atual suporta vários percursos dentro de uma linha/escala ativa. Várias linhas independentes simultâneas para o mesmo motorista ainda não foram habilitadas: o vínculo atual é uma escala ativa por motorista e caminhão. Os percursos de teste continuam sem autorização operacional.

Validação automatizada: 40 testes de autenticação, ID/PIN, escala diária, sequência de etapas e calendário passaram. Cadastro e login de uma conta nova no Firebase real ainda exigem validação na plataforma; nenhuma conta de teste foi criada automaticamente.
