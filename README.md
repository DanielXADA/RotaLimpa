# Rota Limpa

Plataforma de coleta urbana composta por três produtos:

- **Rota Limpa:** aplicativo Android do morador, com ponto de coleta, programação e acompanhamento autorizado do caminhão.
- **GPS RL** (anteriormente GPSColetaRT): aplicativo Android do motorista, com escala, navegação e transmissão mínima da operação.
- **Administração:** aplicação web para terminais, linhas, percursos, frota, motoristas, escalas e planejamento.

## Downloads e acesso à plataforma — 28/10/2026

As fontes atuais na `main` incluem o nome **GPS RL** e a administração 1.2.9/13 com Lixeira. O APK local do motorista permanece 1.2.8/12; os links de APK abaixo continuam apontando para a última entrega no GitHub Releases. Ver [limpeza e alteração do nome](docs/LIMPEZA-E-GPS-RL-2026-10-28.md).

| Produto | Versão disponível | Abrir ou baixar |
| --- | --- | --- |
| **Rota Limpa** — morador | 1.2.4 · código 8 | [Baixar APK](https://github.com/DanielXADA/RotaLimpa/releases/download/validacao-2026-10-28/RotaLimpa-1.2.4-8.apk) |
| **GPSColetaRT** — motorista | 1.2.7 · código 11 | [Baixar APK](https://github.com/DanielXADA/RotaLimpa/releases/download/v1.2.7/GPSColetaRT-1.2.7-11.apk) |
| **Plataforma administrativa** — web | 1.2.9 · código 13, conferida online | [Acessar administração](https://rota-limpa-gps.web.app/) |

Os APKs estão na [versão de validação 1.2.7](https://github.com/DanielXADA/RotaLimpa/releases/tag/v1.2.7), junto das notas e do arquivo [SHA256SUMS.txt](https://github.com/DanielXADA/RotaLimpa/releases/download/v1.2.7/SHA256SUMS.txt) para conferir a integridade. O APK do morador permanece 1.2.4. Como o repositório é privado, entre no GitHub com uma conta que tenha acesso para baixar os anexos.

**Instalação para avaliação:** Android 7.0 ou superior. Os pacotes usam assinatura de desenvolvimento. Para preservar os dados existentes, instale como atualização sobre o mesmo aplicativo e assinatura. A administração exige uma conta administrativa autorizada; os links não concedem acesso às contas.

A administração e o GPSColetaRT 1.2.7 acrescentam o vínculo de aparelho fixo por caminhão, com identificação simples, escolha de escala pelo motorista e reserva de uso no servidor. A impressão de crachás continua disponível. O aplicativo do morador permanece na revisão visual 1.2.4. Os arquivos compilados ficam nos anexos da versão, sem aumentar o histórico das fontes com APKs. Para configurar o primeiro aparelho, consulte [Aparelho fixo por caminhão](docs/APARELHO-FIXO-CAMINHAO-2026-10-28.md); para o estado geral, consulte [Estado do projeto](docs/ESTADO-DO-PROJETO.md).

## Desenvolvimento

A administração 1.2.9 acrescenta a **Lixeira** para motoristas, caminhões, percursos, escalas e cronogramas: exclusão recuperável, restauração e remoção definitiva com confirmação pelo nome e senha administrativa. Cadastros em operação e dependências têm proteção. Ver [funcionamento e limites](docs/LIXEIRA-ADMINISTRATIVA-2026-10-28.md). Esta entrega web foi publicada e as fontes foram autorizadas para consolidação na `main`; nenhum novo APK foi distribuído nesta etapa.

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

A limpeza de 23/10/2026 retirou referências externas, cópias antigas, logs e APKs legados da pasta ativa. O material recuperável e a cópia das fontes estão em `D:\Desenvolvimento\arquivos\RotaLimpa-limpeza-20261023`. Intermediários de compilação podem ser gerados novamente pelo Flutter.

