# Estado do projeto — 04/11/2026

Esta revisão reúne o estado atual do Rota Limpa, preservando o histórico anterior do repositório. A base foi consolidada em 28/10/2026 a partir do desenvolvimento que ocorreu fora do Git. Após a entrega da Lixeira, o responsável autorizou consolidar as alterações mais recentes diretamente na main.

## Produtos

| Produto | Situação conferida |
| --- | --- |
| Rota Limpa, morador | APK 1.2.14, código 18, com referência Stitch integrada; página de instalação no Hosting e APK no GitHub Releases. Instalação desta revisão no aparelho ainda pendente |
| GPS RL, motorista | APK 1.2.10, código 14; disponível no GitHub Releases. Instalação desta versão no MuMu pendente |
| Administração web | Revisão 1.2.13/17 publicada e conferida em https://rota-limpa-gps.web.app/: agenda semanal, grade por turno, navegação rápida e refinamentos de consulta |

A fonte de versão atual declara 1.2.14+18 para o APK do morador. A administração publicada permanece 1.2.13/17 e o GPS RL permanece 1.2.10/14. As fontes das revisões ficam locais, sem novo commit/push. Arquivos compilados, caches, dados locais e credenciais de serviço ficam fora do histórico das fontes. Ver [frontend do morador com Stitch](FRONTEND-MORADOR-STITCH-2026-11-04.md), [frontend administrativo com Stitch](FRONTEND-ADMIN-STITCH-2026-11-03.md), [integração Urban Sanitation Operations](INTEGRACAO-URBAN-SANITATION-2026-11-03.md) e [frontend Rota Limpa Belém](FRONTEND-BELEM-2026-11-03.md).

## Downloads para revisão

- [Rota Limpa 1.2.14/18 — baixar e instalar](https://rota-limpa-gps.web.app/baixar/).
- [GPS RL 1.2.10/14 — APK](https://github.com/DanielXADA/RotaLimpa/releases/download/v1.2.10/GPS-RL-1.2.10-14.apk).
- [Plataforma administrativa online](https://rota-limpa-gps.web.app/).
- [Notas da versão e integridade dos arquivos](https://github.com/DanielXADA/RotaLimpa/releases/tag/v1.2.10).

Os APKs são pacotes com assinatura de desenvolvimento para avaliação em Android 7.0 ou superior. Os downloads exigem acesso ao repositório privado. A plataforma mantém sua autenticação administrativa. A revisão do morador passou por 466 testes Flutter, análise sem problemas e dois testes de integridade da distribuição. Não houve aparelho Android conectado para instalar esta revisão; a operação física e avisos com app fechado não foram validados nesta entrega.

## Entregas principais presentes nas fontes

- Produtos separados para administração, motorista e morador.
- Terminais, linhas, percursos, planejamento por bairros/frota e programação por ponto de coleta.
- Escalas, autenticação do motorista e execução diária com reserva, pausa, retomada e recibo idempotente.
- Navegação compacta para o motorista; acompanhamento público autorizado por sessão, rua, lado, revisão, precisão e validade da posição.
- Quatro etapas de aviso ao morador em primeiro plano, retirada do acompanhamento após passagem e feedback.
- Correção de rejeição intermitente do GPS público por pequena diferença entre relógios, com espera limitada no leitor.
- Frontend do morador com programação semanal, atalhos e estados visuais mais claros.
- Impressão de crachá na administração, com ID, senha e QR Code, em folha A4 ou PDF; ver [detalhes](IMPRESSAO-CRACHA-2026-10-28.md).
- Área protegida de credenciais dos motoristas: consulta, reexibição de QR, vínculo conhecido e renovação com retomada de falha. Contas antigas sem senha conhecida exigem recuperação assistida. Ver [fluxo das credenciais](CREDENCIAIS-MOTORISTAS-2026-10-28.md).

## Evidências e limites

- Suíte Flutter completa mais recente: **454 testes aprovados**, análise estática sem problemas, evidências em `build/belem-*` (03/11/2026). A etapa anterior de relatórios validou exportação e impressão com **7 testes JavaScript**; esses componentes não foram modificados nesta etapa.
- Última bateria das regras e integração: **143 testes aprovados**, incluindo aparelho/caminhão, credenciais, escalas, execução diária, administração, reservas e Lixeira (28/10/2026). A remoção de login por Auth e de dados pelo Firestore foi validada com contas fictícias nos emuladores, mantendo a sessão administrativa. Esta bateria não foi repetida na revisão visual de 03/11; regras e serviços de escrita não foram alterados.
- Aparelho fixo por caminhão e reserva atômica implementados. Primeiro vínculo físico e instalação da atualização no MuMu pendentes; ver [configuração e limites](APARELHO-FIXO-CAMINHAO-2026-10-28.md).
- Ciclo diário exercitado no MuMu com Auth/Firestore locais e contas fictícias: reserva anterior ao GPS, concorrência bloqueada, retomada preservada, quatro avisos Android, recibo único e feedback confirmado no servidor isolado.
- Esse ensaio não comprova a operação com GPS físico e os dois aplicativos de produção. Notificações com o aplicativo fechado não foram entregues como funcionalidade pronta.
- Recuperação administrativa de execuções abandonadas e persistência das etapas de alerta continuam pendentes.
- Os APKs de desenvolvimento ainda usam assinatura de desenvolvimento; a distribuição final exige assinatura própria, conforme README.

## Por onde revisar

1. [Checklist completo de evolução](CHECKLIST-EVOLUCAO-OPERACIONAL.md).
2. [Ciclo diário controlado](VALIDACAO-CICLO-COMPLETO-2026-10-27.md).
3. [Correção de relógio dos alertas](ALERTAS-RELOGIO-2026-10-27.md).
4. [Frontend do morador](FRONTEND-MORADOR-2026-10-27.md).
5. README da raiz para configuração, testes e compilação.

Não publique todas as regras indiscriminadamente: a documentação de publicação exige conferir a fonte ativa e a alteração pretendida. Os arquivos de teste com contas fictícias destinam-se ao ambiente isolado indicado em cada ferramenta.
