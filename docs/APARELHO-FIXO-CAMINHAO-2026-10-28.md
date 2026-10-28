# Aparelho fixo por caminhão — 28/10/2026

## Operação

O GPSColetaRT 1.2.7/11 identifica a instalação independentemente da conta do motorista. Sair da conta não desfaz o vínculo. A administração 1.2.7/11 oferece **Caminhões e aparelhos → Gerenciar aparelhos**.

1. Instalar a atualização do GPSColetaRT no aparelho que ficará no caminhão, preservando os dados.
2. Entrar como motorista do terminal e tocar em **Identificar este caminhão**.
3. Copiar o código gerado; o pedido vale 15 minutos.
4. Na administração, abrir **Caminhões e aparelhos → Gerenciar aparelhos → Vincular aparelho ao caminhão**. Colar o código, selecionar um caminhão existente ou informar uma identificação simples, como Caminhão 05. Confirmar o acesso administrativo.
5. No GPSColetaRT, tocar em **Conferir vínculo e atualizar**. O nome do caminhão passa a aparecer junto à escala; o motorista pode escolher uma oferta do seu terminal e iniciar o percurso.

Não é necessário cadastrar separadamente placa, modelo ou capacidade. O vínculo cria o registro mínimo em `veiculos`, preservando a compatibilidade e os históricos. Os cadastros existentes continuam disponíveis para seleção, sem duplicação deliberada. O terminal vem do motorista que gerou o pedido. Uma escala antiga atribuída explicitamente a outro caminhão precisa ser revisada pela central.

## Identidade e segurança

- Identificador aleatório de 192 bits, persistido por instalação; não é IMEI, identificação automática do chassi ou prova de integridade do hardware. Reinstalar ou limpar os dados exige novo vínculo; atualizar normalmente preserva a identificação. O APK do caminhão exclui preferências e bancos da transferência padrão para outro aparelho.
- Pedido temporário em `solicitacoes_aparelhos`, sem enumeração pelo motorista. Aprovação/revogação em `aparelhos_caminhoes`, apenas pela administração com autenticação recente. Moradores e pessoas sem login não podem ler essas coleções.
- Um caminhão aponta para um único aparelho ativo. A transferência exige revogar o vínculo anterior. Uma coleta ativa ou pausada impede revogação e arquivamento do caminhão.
- O início reserva atomicamente o diário, a escala e `caminhoes_operacao/{caminhaoId}`. Duas contas ou escalas concorrentes não podem usar o mesmo caminhão ao mesmo tempo. A pausa conserva a reserva; a conclusão só libera o caminhão com o recibo na mesma transação.
- A identidade física é registrada no diário (`aparelhoId`, `caminhaoId`, `caminhaoNome`) junto ao motorista e percurso. A identidade operacional antiga da rota permanece preservada para não quebrar telemetria, alertas e recibos existentes.
- **Gerenciar aparelhos** mostra o caminhão, terminal, motorista e percurso em execução, ou a situação livre/pausada. O nome físico também aparece nos detalhes da navegação.
- Novos inícios exigem vínculo no servidor. Execuções antigas já reservadas continuam podendo ser encerradas pelo protocolo anterior. A exceção administrativa explícita `configuracao_administrativa/migracao_aparelhos.permitirLegado` existe para migrações assistidas; não foi habilitada nesta entrega. A suíte legada a usa somente no emulador.

O vínculo é com a instalação autorizada. Cópia por ferramentas com acesso privilegiado ou adulteração do dispositivo não são impedidas por uma identidade local; atestação de aparelho e gerenciamento corporativo não fazem parte desta versão.

## Validação e pendências

- 415 testes Flutter aprovados; análise estática sem problemas.
- 129 testes das regras atuais aprovados, incluindo os 13 cenários novos: vínculo, privacidade, validade do pedido, concorrência entre motoristas, pausa/retomada, encerramento atômico e bloqueios administrativos.
- Nenhum caminhão, aparelho ou escala real foi criado, reivindicado ou iniciado durante os testes.
- Pendente: autorizar o primeiro aparelho com a identificação física confirmada pelo operador e validar o percurso real. O plano gratuito foi mantido; não foram adicionadas Functions.

Evidências locais: `build/truck-device-*.log`. Publicação e integridade devem ser conferidas nos recibos `build/truck-device-publication.json` e `build/truck-device-hosting-verification.json`.

## Entrega conferida

- Fontes da funcionalidade: commit `02eb16252bc4a741d345dfe388840d439e2bf4c8`, enviado à `main`.
- [APKs e somas de verificação](https://github.com/DanielXADA/RotaLimpa/releases/tag/v1.2.7) publicados no repositório privado. GPSColetaRT 1.2.7/11: SHA256 `2603db514dbbc74bb634b709edf1f15be278cd04477146845e4622b8fb142b88`. Rota Limpa permanece 1.2.4/8.
- Hosting 1.2.7/11 confirmado por leitura pública; `main.dart.js` corresponde ao compilado local, SHA256 `670ae3572faa822e5167792e88803d7b3514f4b10136e69f4afbda103d40907e`.
- Regras publicadas e relidas: `projects/rota-limpa-gps/rulesets/bb48a63d-0ce8-4982-b7a1-d5c1c44d4c18`, SHA256 `fc2bff74a4b75d00818df4c0c0715a43c5a7ee6e02325fb6c3dfa41642fe87b8`. A publicação verificou que a base ativa continuava sendo a revisão conhecida.
- MuMu: instância RotaLimpa encontrada, Android desligado e nenhum aparelho ADB conectado. Nenhuma instalação ou vinculação de caminhão real foi anunciada como concluída.
