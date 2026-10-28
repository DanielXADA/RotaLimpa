# Estado do projeto — 28/10/2026

Esta revisão reúne o estado local atual do Rota Limpa, preservando o histórico anterior do repositório. O desenvolvimento recente ocorreu fora do Git; este commit consolida essas entregas e não reconstrói artificialmente commits por etapa.

## Produtos

| Produto | Situação conferida |
| --- | --- |
| Rota Limpa, morador | APK 1.2.4, código 8, instalado no MuMu; frontend revisado |
| GPSColetaRT, motorista | APK 1.2.3, código 7, instalado no MuMu |
| Administração web | Hosting publicado em https://rota-limpa-gps.web.app/, última entrega conferida 1.2.3/7 |

A versão declarada nas fontes é 1.2.4+8. APKs, arquivos compilados, caches, dados locais e credenciais de serviço ficam fora do commit.

## Downloads para revisão

- [Rota Limpa 1.2.4/8 — APK](https://github.com/DanielXADA/RotaLimpa/releases/download/validacao-2026-10-28/RotaLimpa-1.2.4-8.apk).
- [GPSColetaRT 1.2.3/7 — APK](https://github.com/DanielXADA/RotaLimpa/releases/download/validacao-2026-10-28/GPSColetaRT-1.2.3-7.apk).
- [Plataforma administrativa online](https://rota-limpa-gps.web.app/).
- [Notas da versão e integridade dos arquivos](https://github.com/DanielXADA/RotaLimpa/releases/tag/validacao-2026-10-28).

Os APKs são pacotes de desenvolvimento para avaliação em Android 7.0 ou superior. O download exige uma conta com acesso ao repositório privado; a plataforma mantém sua autenticação administrativa.

## Entregas principais presentes nas fontes

- Produtos separados para administração, motorista e morador.
- Terminais, linhas, percursos, planejamento por bairros/frota e programação por ponto de coleta.
- Escalas, autenticação do motorista e execução diária com reserva, pausa, retomada e recibo idempotente.
- Navegação compacta para o motorista; acompanhamento público autorizado por sessão, rua, lado, revisão, precisão e validade da posição.
- Quatro etapas de aviso ao morador em primeiro plano, retirada do acompanhamento após passagem e feedback.
- Correção de rejeição intermitente do GPS público por pequena diferença entre relógios, com espera limitada no leitor.
- Frontend do morador com programação semanal, atalhos e estados visuais mais claros.

## Evidências e limites

- Última suíte Flutter completa: **391 testes aprovados**, análise estática sem problemas (27/10/2026).
- Última bateria das regras de segurança: **104 testes aprovados**, antes da revisão exclusivamente visual do morador.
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
