# Login por CPF — preparado, não ativado

Estado em 05/10/2026: por escolha explícita do usuário, o projeto permanece sem faturamento. Nenhuma função foi publicada, segredo criado ou plano alterado. O aplicativo distribuído continua mostrando e-mail e senha.

O cidadão poderá usar CPF e a senha existente após ativação do serviço seguro. A implementação preserva o mesmo usuário Firebase e não cria uma segunda conta. Motorista e administração mantêm login por e-mail.

## Implementação e limites

O cliente somente transmite credenciais a um endpoint HTTPS configurado por CPF_LOGIN_ENDPOINT. Sem essa configuração, a opção CPF não aparece. O servidor consulta o CPF privadamente, exige um único perfil cidadão, verifica a senha no Firebase Authentication e somente então emite um token de acesso. Não retorna o e-mail nem identifica se uma conta existe. Há limites distribuídos de tentativas por CPF e IP, com identificadores protegidos por HMAC; o código não registra credenciais ou tokens.

A preparação está em backend/cpf-login e firebase.cpf-login.json. Seis testes do serviço e os testes Flutter passaram. Isso não equivale a validação de um serviço publicado.

## Pendências para eventual ativação

- Autorização futura para plano Blaze e avaliação de custos, conforme documentação Firebase: https://firebase.google.com/docs/projects/billing/firebase-pricing-plans.
- Criar chave dedicada de servidor restrita à API de autenticação; preservar as restrições da chave web existente.
- Provisionar CPF_AUTH_API_KEY e CPF_RATE_HMAC_KEY como segredos, sem arquivos de credenciais no repositório.
- Configurar somente as permissões necessárias para assinatura de tokens e origens web realmente utilizadas.
- Definir retenção/limpeza dos registros de limite e proteção adicional contra abuso.
- Definir unicidade e alterações confiáveis do CPF: atualmente duplicidades falham de modo seguro, mas podem impedir o acesso por CPF. Revisar cadastros antigos antes da ativação.
- Publicar e validar o serviço, configurar CPF_LOGIN_ENDPOINT no aplicativo e testar acesso real, bloqueios e recuperação por e-mail.

Nenhuma dessas pendências de ativação foi executada nesta etapa. Login por e-mail permanece disponível.
