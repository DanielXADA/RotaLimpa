# Rota Limpa

Plataforma de coleta urbana composta por três produtos:

- **Rota Limpa:** aplicativo Android do morador, com ponto de coleta, programação e acompanhamento autorizado do caminhão.
- **GPSColetaRT:** aplicativo Android do motorista, com escala, navegação e transmissão mínima da operação.
- **Administração:** aplicação web para terminais, linhas, percursos, frota, motoristas, escalas e planejamento.

## Desenvolvimento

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

