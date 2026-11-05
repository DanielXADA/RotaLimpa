# Administração Rota Limpa com referências do Stitch

Revisão de 03/11/2026. O ZIP fornecido pelo responsável contém 13 telas em PNG/HTML e um documento de estilo. Os arquivos foram lidos como referência de desenho; scripts, imagens externas, dados e alegações dos exemplos não foram incorporados como funcionalidades.

## Aplicação das referências

| Área | Aplicação na plataforma Flutter existente |
| --- | --- |
| Estrutura geral | Menu por Operação, Planejamento, Cadastros, Atendimento e Administração; recolhimento no desktop; perfil no rodapé; cabeçalho com contexto, conexão e acesso aos alertas. |
| Painel | Indicadores calculados pelos registros consultados, mapa maior, seleção de caminhão com centralização da posição recente, execuções monitoradas e pendências com navegação para sua origem. |
| Motoristas | Busca por nome, ID, contato e terminal; filtro por atribuição ou renovação pendente; tabela com detalhe no desktop e cartões com detalhe sob demanda no celular. Consulta de credenciais, impressão e edição continuam nos fluxos protegidos existentes. |
| Caminhões e aparelhos | Mesmo padrão de lista e detalhe, filtros por cadastro/atribuição e acesso ao vínculo de aparelho fixo. Nenhum sensor ou indicador de hardware foi simulado. |
| Escalas | Indicadores, busca por linha, código, percurso, motorista e terminal; filtros de turno, situação e forma de atribuição; identificação visual de rascunho, oferta e atribuição administrativa. Ações existentes preservadas. |
| Percursos | Três entradas claras para desenho, geração por bairros e planos da frota; busca e filtros por revisão/liberação/teste; ações de revisão, alertas e Lixeira preservadas. |
| Editor manual e bairros | Mapa amplo com painel lateral de controles em telas grandes; disposição vertical e controles roláveis em telas menores. Cálculo, simulação, autorização e revisão permanecem nos serviços existentes. |
| Planejamento da frota | Entrada própria no menu; apresentação dos planos reais, etapas e acesso à geração por bairros. Rascunhos continuam sem ativação automática de escalas. |
| Terminais e linhas | Seletores de terminais em grade, linhas em painel próprio, busca por código/nome e ações de edição e simulação existentes. |
| Programação por ponto | Cabeçalho e indicadores da página consultada, dias e situação com rótulos; diagnóstico individual com hierarquia visual compartilhada. Totais não são apresentados como cobertura global nem confirmação de aviso. |
| Alertas | Explicação das quatro etapas e conferências reais da operação, com acesso ao diagnóstico do morador. Nenhuma taxa de leitura/entrega foi criada. |
| Lixeira | Cabeçalho, busca por nome/ID e orientação sobre recuperação. Mantém confirmação por nome/senha, travas, retomada e ausência de exclusão automática. |
| Perfil e configurações | Cabeçalhos, superfícies, botões e navegação consistentes; removido o atalho duplicado para Lixeira, que possui entrada própria. |

## Elementos dos exemplos sem integração correspondente

Não foram ativados sensores de temperatura, bateria/IMEI, rádio, telemetria hospitalar, MTR, manutenções preventivas, integração climática, WhatsApp/SMS, biometria, 2FA, blockchain ou alegações de homologação municipal. Os exemplos de números, pessoas, endereços e versões do Stitch não alimentam indicadores de produção. A retenção automática de 30 dias do exemplo não foi aplicada à Lixeira.

## Preservação dos fluxos

As mudanças se concentram em apresentação, filtros locais e navegação. Mantêm os serviços, contratos de dados, reautenticação, confirmação de ações sensíveis e regras existentes. Nenhuma migração de dados, ativação de coleta, cadastro demonstrativo ou exclusão em produção integra esta entrega.

O tema administrativo usa azul-marinho e verde da identidade atual, componentes compartilhados, texto de ação secundária com maior contraste e controles adequados a telas pequenas. A revisão não exige novo APK dos aplicativos do morador ou motorista.

## Validação

Os testes de interface cobrem busca por ID, exclusão dos arquivados das listas, combinação de filtros, permanência da atribuição ao filtrar, navegação e consulta de detalhe em 360×640 com fonte 1,8, além da proporção do mapa e acesso aos controles nos dois formatos. As imagens de `build/stitch-preview/` usam componentes reais com dados fictícios e mapa substituído, sem representar uma operação de produção.

Evidências locais: `build/stitch-layout-final-2.log`, `build/stitch-analyze-final.log`, `build/stitch-flutter-all.log`, `build/stitch-web-build.log`, `build/stitch-hosting-deploy.log` e `build/stitch-hosting-verification.json`. A suíte de regras não foi repetida, pois esta entrega não altera regras nem serviços de escrita.

Resultado dos checks locais: **432 testes Flutter aprovados**, análise estática sem problemas, compilação web 1.2.11/15 concluída. Nenhum novo APK, release, commit ou push foi executado nesta revisão.

Hosting publicado e conferido em 03/11/2026, às 22h04, horário de Fortaleza. O arquivo principal recebido de `https://rota-limpa-gps.web.app/` corresponde ao compilado: SHA256 `430dea3586416cd2c3f9759376a285dc68091f6266ef885426de70ee16563d35`. A main local e remota continuam em `d35389010c8b13257739820494aafc963714bcf2`; as alterações desta entrega estão somente na área de trabalho.
