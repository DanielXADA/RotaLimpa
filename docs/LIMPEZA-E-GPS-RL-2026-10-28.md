# Limpeza de cadastros e nome GPS RL — 28/10/2026

Exclusões executadas no Firebase `rota-limpa-gps`, conforme solicitação do usuário:

- Quatro cadastros de motoristas, incluindo dois arquivados, e suas quatro contas de autenticação.
- Dois veículos. Não havia veículos arquivados adicionais.
- Credenciais e acessos associados aos motoristas removidos, além de seus documentos subordinados: 18 documentos no primeiro lote.
- Três percursos arquivados, após confirmação específica do usuário e conferência de ausência de referência em linha ou escala ativa: mais três documentos.

Não havia execução em andamento. Uma escala manual foi devolvida a Rascunho e uma rota teve a atribuição retirada e o status alterado para Cancelada, evitando referências operacionais a cadastros apagados. A exclusão e a retirada das atribuições ocorreram em um único commit de dados, com conferência das versões dos documentos inventariados. As contas de autenticação foram excluídas em seguida e sua ausência foi confirmada.

Moradores, administradores, linhas, percursos não arquivados, programações e históricos operacionais globais foram preservados. A conferência posterior confirmou ausência dos motoristas, veículos e contas visadas; os três percursos arquivados também deixaram de existir.

O nome exibido do aplicativo do motorista foi alterado de GPSColetaRT para **GPS RL**, incluindo o Android, títulos, orientações administrativas e crachás. Identificador Android preservado: `br.com.rotalimpa.caminhao`; o formato de login e QR Code não mudou. Versão das fontes e nova compilação: **1.2.8+12**. Nenhuma alteração foi enviada à `main`, nem foi criada uma nova versão no GitHub nesta etapa.

Validação: 415 testes Flutter aprovados e análise estática sem problemas. A limpeza usou inventário com impressão digital e pré-condições de versão; não mudou as regras do Firestore.

Evidências locais, sem senhas: `build/driver-vehicle-cleanup-receipt.json`, `build/archived-courses-cleanup-receipt.json`, `build/gps-rl-*.log` e recibos de conferência da versão publicada.

Entrega: APK `D:\Desenvolvimento\entregas\rotalimpa\GPS-RL-1.2.8-12\GPS-RL-1.2.8-12.apk`, nome Android GPS RL, versão 1.2.8/12, assinatura validada. SHA256: `4e4e55f03f134295285fb87bf76bfcbf1e195f14f981054ab98ae5c950e0808a`. Não foi instalado automaticamente no MuMu.

Administração web 1.2.8/12 publicada e conferida em https://rota-limpa-gps.web.app/. Arquivos online correspondem aos compilados locais, incluindo o auxiliar de impressão com o novo nome. `main.dart.js`: SHA256 `b8492fd1a13636ff40e4f92ba06a4e6c94cfeec2963f6a9403896a228027f02b`.

A main local e remota continuam no commit `d48694b4e37775b12756a7378f61ae7464fc1c85`; alterações desta revisão permanecem sem commit/push.
