# Identificadores Android independentes — 05/10/2026

| Produto | Variante | Pacote Android | Entrada |
| --- | --- | --- | --- |
| Original | legacy (padrão) | com.example.coleta_gps | lib/main.dart |
| Caminhão | caminhao | br.com.rotalimpa.caminhao | lib/main_driver.dart |
| Cidadão | cidadao | br.com.rotalimpa.cidadao | lib/main_citizen.dart |

Os dois registros novos foram confirmados no console do projeto `rota-limpa-gps`. Os dados, as contas e as regras existentes são compartilhados; cada instalação possui sessão e armazenamento locais próprios. O login existente pode ser usado no produto correspondente, mas a sessão não é copiada automaticamente entre aplicativos. Coletas locais pendentes continuam no aplicativo original.

As configurações Android por variante foram montadas a partir da configuração pública existente do mesmo projeto, com os identificadores novos confirmados no console:

- Caminhão: `1:28747625167:android:1d19f99884e7a208b4fdba`.
- Cidadão: `1:28747625167:android:33a628216535d319b4fdba`.

O download do console não foi recuperado pela ferramenta e a CLI não estava autenticada. Nenhuma credencial privada foi copiada. Android passa a inicializar Firebase a partir da configuração nativa da variante; web mantém sua configuração atual.

```powershell
. D:\Desenvolvimento\ambiente.ps1
flutter run --flavor caminhao -t lib/main_driver.dart
flutter run --flavor cidadao -t lib/main_citizen.dart
flutter run --flavor legacy -t lib/main.dart
```

A activity mantém seu nome completo original para funcionar com os novos pacotes. Os nomes de instalação distinguem Caminhão e Cidadão. Não é necessário desinstalar a versão original.

A assinatura ainda é de desenvolvimento. Distribuição pública e a validação das restrições das chaves de mapas ficam pendentes. Não foram alteradas regras de acesso, permissões administrativas ou faturamento.

Fontes técnicas: https://docs.flutter.dev/deployment/flavors e https://firebase.google.com/docs/projects/multiprojects.

## Resultado da integração

- Os três pacotes coexistem no MuMu: original, caminhão e cidadão.
- As duas novas instalações abriram a tela de login e inicializaram Firebase.
- Cadastro público visível no cidadão e ausente no caminhão.
- A versão original permaneceu em 1.0.0, com a mesma data de atualização (04/10/2026 12:59:37).
- A suíte completa de 144 testes passou após a configuração nativa; os 9 testes de login e separação passaram após os ajustes finais de texto, incluindo 2 testes novos.
- Análise do código sem avisos.
- A autenticação com uma conta real e a abertura dos mapas nos novos pacotes devem ser conferidas após o usuário entrar. Essa etapa não valida automaticamente restrições de chaves de mapas.

Atalho para selecionar a variante e sua entrada sem misturá-las:

```powershell
.\tool\iniciar-produto.ps1 -Produto cidadao
.\tool\iniciar-produto.ps1 -Produto caminhao -Compilar
```

As versões finais foram recompiladas e instaladas no MuMu, com os títulos Cidadão e Caminhão confirmados pela acessibilidade. A versão web da administração também foi recompilada após o ajuste do login. O aplicativo do cidadão ficou aberto para o usuário entrar com sua conta existente.


## Nomes e ícone — 08/10/2026

- Morador: **Rota Limpa**. Ícone fornecido pelo usuário preservado em `assets/images/icone_cidadao.png`, com recursos Android próprios da variante `cidadao`.
- Motorista: **GPSColetaRL**. Ícone anterior preservado.
- Pacotes, assinatura de desenvolvimento e configurações Firebase permanecem iguais, permitindo atualização das instalações existentes.
- Regeneração do ícone: `dart run flutter_launcher_icons -f flutter_launcher_icons-cidadao.yaml`.


### Revisão do ícone e abertura do morador

Ícone substituído pela primeira imagem enviada em 08/10/2026; a segunda foi preservada em `assets/images/splash_cidadao.png`. A arte completa aparece durante a inicialização do Firebase e a verificação da sessão, com ajuste proporcional em retrato e paisagem. Android 12+ mantém a abertura inicial do sistema com o ícone e fundo azul; em seguida apresenta a arte completa no Flutter. Os recursos nativos são exclusivos da variante cidadao.

Validação: 4 testes de abertura/separação de produtos passaram; análise dos arquivos alterados sem erros.


### Abertura contínua e validação no MuMu

Revisão de 08/10/2026: Android 12+ usa desenho transparente na abertura inicial, sobre o mesmo fundo azul da arte. A splash Flutter permanece por pelo menos dois segundos contados após a imagem ser desenhada. A inicialização do sistema e a consulta da sessão podem aumentar o tempo total. APK recompilado e instalado com atualização preservando dados no MuMu (127.0.0.1:16416). Conferidas a arte da splash e a página Minha Coleta com a sessão anterior preservada.
