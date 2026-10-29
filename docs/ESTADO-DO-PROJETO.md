# Estado do projeto — 28/10/2026

Esta revisão reúne o estado atual do Rota Limpa, preservando o histórico anterior do repositório. A base foi consolidada em 28/10/2026 a partir do desenvolvimento que ocorreu fora do Git. Após a entrega da Lixeira, o responsável autorizou consolidar as alterações mais recentes diretamente na main.

## Produtos

| Produto | Situação conferida |
| --- | --- |
| Rota Limpa, morador | APK 1.2.4, código 8, instalado no MuMu; frontend revisado |
| GPS RL, motorista | APK local 1.2.8, código 12; novo nome e identificador de instalação preservado. Instalação no MuMu pendente |
| Administração web | Hosting publicado em https://rota-limpa-gps.web.app/, versão 1.2.9/13 e integridade conferidas online; Lixeira disponível |

A revisão atual declara 1.2.9+13 para a administração com Lixeira. O APK local GPS RL permanece 1.2.8/12. As fontes foram consolidadas para a main após autorização; não foi criada uma nova entrega no GitHub Releases. O link de APK do motorista abaixo aponta para a entrega anterior 1.2.7. Ver [limpeza e novo nome](LIMPEZA-E-GPS-RL-2026-10-28.md) e [Lixeira administrativa](LIXEIRA-ADMINISTRATIVA-2026-10-28.md). APKs, arquivos compilados, caches, dados locais e credenciais de serviço ficam fora do commit.

## Downloads para revisão

- [Rota Limpa 1.2.4/8 — APK](https://github.com/DanielXADA/RotaLimpa/releases/download/validacao-2026-10-28/RotaLimpa-1.2.4-8.apk).
- [GPSColetaRT 1.2.7/11 — APK](https://github.com/DanielXADA/RotaLimpa/releases/download/v1.2.7/GPSColetaRT-1.2.7-11.apk).
- [Plataforma administrativa online](https://rota-limpa-gps.web.app/).
- [Notas da versão e integridade dos arquivos](https://github.com/DanielXADA/RotaLimpa/releases/tag/v1.2.7).

Os APKs são pacotes de desenvolvimento para avaliação em Android 7.0 ou superior. O download exige uma conta com acesso ao repositório privado; a plataforma mantém sua autenticação administrativa.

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

- Última suíte Flutter completa: **427 testes aprovados**, análise estática sem problemas (28/10/2026). Impressão local: quatro testes JavaScript adicionais aprovados na entrega anterior.
- Última bateria das regras e integração: **143 testes aprovados**, incluindo aparelho/caminhão, credenciais, escalas, execução diária, administração, reservas e Lixeira. A remoção de login por Auth e de dados pelo Firestore foi validada com contas fictícias nos emuladores, mantendo a sessão administrativa.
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
