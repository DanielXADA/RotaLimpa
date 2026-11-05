# Rota Limpa

Plataforma de coleta urbana composta por três produtos:

- **Rota Limpa:** aplicativo Android do morador, com ponto de coleta, programação e acompanhamento autorizado do caminhão.
- **GPS RL** (anteriormente GPSColetaRT): aplicativo Android do motorista, com escala, navegação e transmissão mínima da operação.
- **Administração:** aplicação web para terminais, linhas, percursos, frota, motoristas, escalas e planejamento.

## Downloads e acesso à plataforma — 04/11/2026

O **Rota Limpa 1.2.14/18** incorpora a referência do Stitch ao aplicativo do morador: quatro abas, cadastro guiado, perfil, avisos observados no aparelho e feedback confirmado. O GPS RL permanece 1.2.10/14 e a administração permanece 1.2.13/17.

| Produto | Versão disponível | Abrir ou baixar |
| --- | --- | --- |
| **Rota Limpa** — morador | 1.2.14 · código 18 | [Página de download](https://rota-limpa-gps.web.app/baixar/) · [Versão e APK](https://github.com/DanielXADA/RotaLimpa/releases/tag/v1.2.14) |
| **GPS RL** — motorista | 1.2.10 · código 14 | [Baixar APK](https://github.com/DanielXADA/RotaLimpa/releases/download/v1.2.10/GPS-RL-1.2.10-14.apk) |
| **Plataforma administrativa** — web | 1.2.13 · código 17 | [Acessar administração](https://rota-limpa-gps.web.app/) |

Os APKs estão no GitHub Releases privado: entre com uma conta autorizada para baixar os anexos. O [SHA-256 do morador](https://rota-limpa-gps.web.app/downloads/RotaLimpa-1.2.14-18.sha256.txt) e a página de instalação ficam no Hosting. O GPS RL continua na [entrega 1.2.10](https://github.com/DanielXADA/RotaLimpa/releases/tag/v1.2.10). O plano Spark do Firebase bloqueia hospedagem de APKs; o plano gratuito foi mantido. Os links não concedem acesso às contas do sistema.

**Instalação para avaliação:** Android 7.0 ou superior. Os pacotes usam assinatura de desenvolvimento. Para preservar os dados existentes, instale como atualização sobre o mesmo aplicativo e assinatura. A administração exige uma conta administrativa autorizada; os links não concedem acesso às contas.

A administração e o GPSColetaRT 1.2.7 acrescentaram o vínculo de aparelho fixo por caminhão, com identificação simples, escolha de escala pelo motorista e reserva de uso no servidor. A impressão de crachás continua disponível. Os APKs ficam fora do histórico das fontes. Para configurar o primeiro aparelho, consulte [Aparelho fixo por caminhão](docs/APARELHO-FIXO-CAMINHAO-2026-10-28.md); para o estado geral, consulte [Estado do projeto](docs/ESTADO-DO-PROJETO.md).

## Desenvolvimento

A revisão do morador 1.2.14 adapta o ZIP, a gravação e a documentação do Stitch aos serviços existentes. Preserva autenticação real, programação aprovada por ponto, liberação do mapa pela aproximação e três respostas de feedback. Histórico e preferências ficam no aparelho, separados por conta quando apropriado. Não ativa OTP, WhatsApp, gov.br, biometria ou sensores simulados. Os avisos operacionais continuam exigindo o app aberto. Ver [adaptação do aplicativo do morador](docs/FRONTEND-MORADOR-STITCH-2026-11-04.md).

A revisão administrativa 1.2.11 organiza a navegação em grupos, amplia o mapa dos editores, acrescenta filtros de escalas e percursos e apresenta cadastros em lista com detalhe. Referências visuais, adaptações e limites estão em [Frontend administrativo com Stitch](docs/FRONTEND-ADMIN-STITCH-2026-11-03.md). Esta revisão não altera os APKs ou as regras do banco; suas fontes permanecem na área de trabalho até nova consolidação no Git.

A revisão 1.2.12 aproveita as ferramentas úteis da referência Urban Sanitation Operations: mapa com busca e filtros, ampliação, histórico paginado com revisão das amostras GPS, respostas dos moradores e CSV. As consultas usam dados reais existentes; indicadores de sensores, pesagem, combustível e rádio do protótipo não foram apresentados como funcionalidades prontas. Ver [adaptações e limites da integração](docs/INTEGRACAO-URBAN-SANITATION-2026-11-03.md).

A revisão 1.2.13 aplica a referência Rota Limpa Belém à agenda das escalas, terminais, visualização por turno, busca rápida de telas, resumo do editor, filtros de atendimento e acabamento responsivo. Foram mantidos os dados e mecanismos reais, sem importar sensores e comandos simulados. Ver [detalhamento da adaptação](docs/FRONTEND-BELEM-2026-11-03.md).

A administração 1.2.9 acrescenta a **Lixeira** para motoristas, caminhões, percursos, escalas e cronogramas: exclusão recuperável, restauração e remoção definitiva com confirmação pelo nome e senha administrativa. Cadastros em operação e dependências têm proteção. Ver [funcionamento e limites](docs/LIXEIRA-ADMINISTRATIVA-2026-10-28.md). A entrega da Lixeira foi publicada na web; os APKs atuais estão na tabela de downloads acima.

Copie `.env.example` para `.env` e preencha os valores do ambiente. No Android, configure também `MAPS_API_KEY` em `android/local.properties` ou como propriedade do Gradle. Os arquivos locais de ambiente e assinatura são ignorados pelo controle de versão.

Comandos principais (execute na pasta do projeto):

```text
flutter pub get
flutter analyze
flutter test
powershell -File scripts/build_product.ps1 -Produto cidadao
powershell -File scripts/build_product.ps1 -Produto caminhao
powershell -File scripts/build_product.ps1 -Produto admin
```

O serviço de login por CPF fica em `backend/cpf-login`. Execute seus testes com Node.js 22:

```text
npm test
npm audit --omit=dev
```

## Regras do Firebase

As regras em produção foram construídas por publicações incrementais. `firestore.rules` é a fonte local utilizada pelos testes; o estado ativo deve ser consultado antes de publicar qualquer alteração. Por segurança, `firebase.json` não associa regras a um deploy comum.

Não execute uma publicação geral de regras. Use somente os scripts de `scripts/`, que baixam a versão ativa, aplicam o acréscimo esperado, compilam uma candidata e verificam a versão publicada. Os testes locais de segurança ficam em `test/firebase` e usam `firebase.security-tests.json`.

## Distribuição Android

Os APKs locais ainda usam a chave de desenvolvimento. Antes de distribuir nas lojas ou fora do ambiente de teste, crie um cofre de assinatura de produção, configure `android/key.properties`, restrinja as chaves do Google Maps por pacote e SHA-1/SHA-256 e incremente `version` em `pubspec.yaml`.

## Credenciais dos motoristas

Na administração, abra **Motoristas → Credenciais e QR Code** e confirme sua senha administrativa. Novos cadastros guardam ID e senha em uma área exclusiva da administração, permitindo reexibir o QR e renovar o acesso. Senhas antigas não armazenadas precisam ser vinculadas quando conhecidas ou recuperadas de forma assistida. A troca de ID exige GPSColetaRT 1.2.5 ou superior. O plano gratuito foi mantido. Consulte [o fluxo e seus limites](docs/CREDENCIAIS-MOTORISTAS-2026-10-28.md).

Em **Credenciais e QR Code → Imprimir crachá**, a plataforma abre a impressão do navegador com nome, ID, senha e QR Code. É possível imprimir ou salvar em PDF. Consulte [o funcionamento e a conferência da impressão](docs/IMPRESSAO-CRACHA-2026-10-28.md).

## Documentação

Para conhecer o andamento atual e seus limites, comece por [Estado do projeto — 28/10/2026](docs/ESTADO-DO-PROJETO.md).

O plano atual de trabalho está em [Checklist de evolução operacional](docs/CHECKLIST-EVOLUCAO-OPERACIONAL.md), com etapas concluídas e pendentes. A consulta por morador fica em Central de alertas → Diagnosticar atendimento do morador.

Decisões funcionais e registros de publicação ficam em `docs/`. Consulte especialmente os documentos de alertas reais, programação por ponto, terminais/linhas/escalas e planejamento da frota antes de alterar contratos de dados.

## Organização do projeto

- `lib/` e `assets/`: código e recursos dos três produtos.
- `android/`, `ios/`, `windows/` e `web/`: configurações das plataformas.
- `backend/cpf-login/`: serviço de autenticação por CPF.
- `test/`: testes de comportamento e segurança; necessários para validar alterações.
- `scripts/`: compilação, execução local e publicação controlada das regras.
- `tool/`: auditorias de percursos e verificações em aparelhos.
- `docs/`: contratos funcionais, decisões e registros de validação.
- `build/app/outputs/flutter-apk/`: APKs atuais do cidadão e do motorista.
- `build/web/`: painel administrativo compilado para publicação.

Para publicar a plataforma, compile sempre o produto `admin` antes de executar o deploy de Hosting. Os APKs usam entradas próprias; a variante `legacy` existe apenas para compatibilidade com instalações antigas.

O Hosting executa `scripts/prepare_app_download.cjs` antes da publicação para preservar a página de instalação, o manifesto e o checksum. O script usa `web/app-download.json` e confere o APK local quando disponível; `ROTALIMPA_DELIVERIES` permite indicar outra pasta de entregas. APKs são excluídos do Hosting e ficam nos anexos do GitHub Releases. A versão 1.2.14 publica o artefato da área de trabalho sem atualizar a main: o código-fonte automático da tag ainda corresponde à base anterior. Não execute uma nova compilação do produto `admin` com a versão do morador sem definir a versão da entrega administrativa.

A limpeza de 23/10/2026 retirou referências externas, cópias antigas, logs e APKs legados da pasta ativa. O material recuperável e a cópia das fontes estão em `D:\Desenvolvimento\arquivos\RotaLimpa-limpeza-20261023`. Intermediários de compilação podem ser gerados novamente pelo Flutter.

