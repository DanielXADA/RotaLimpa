# Percurso de teste no aplicativo — 04/10/2026

O menu do motorista recebeu a opção Percurso de teste. Ela abre uma tela independente com o circuito São Brás de aproximadamente 1,03 km, identificado como SIMULAÇÃO. A abertura não inicia movimento: o usuário escolhe Iniciar simulação.

Controles: iniciar, pausar, retomar e reiniciar. Reiniciar volta a zero e aguarda nova ação. Colocar o aplicativo em segundo plano pausa a simulação; voltar não retoma automaticamente. Sair da tela cancela o temporizador e descarta apenas o estado em memória do teste.

A tela usa GeoRoutingService para densificar a geometria e verificar o progresso. Não instancia TrackingCubit, TrackingRepository, serviço GPS, armazenamento de sessão ou fila de sincronização. O aplicativo normal mantém sua conexão Firebase habitual; esta tela não faz consultas ou escritas, nem gera históricos ou veículo ativo. O desenho é esquemático e a posição é virtual.

A geometria foi movida para lib/models/saobras_test_route_data.dart. A ferramenta de geração atualiza esse arquivo. O arquivo em tool exporta a mesma fonte, evitando divergência entre simulação isolada e aplicativo normal.

## Validação

135 testes Flutter aprovados, incluindo cinco novos testes: início manual, pausa/retomada/conclusão/reinício, pausa em segundo plano sem retomada automática, cancelamento ao sair e abertura pelo menu. Análise estática sem problemas. APK normal compilado e instalado no MuMu preservando os dados.

Conferência no MuMu com a conta São Brás conectada: opção visível no menu; tela abriu com Pronto para simular e 0/69; após iniciar chegou a Simulação concluída • 100% e 69/69. Pausa e segundo plano foram verificados em testes de tela automatizados. O teste foi reiniciado ao término da conferência para aguardar ação do usuário.

Evidências: D:\Desenvolvimento\temporarios\teste-menu.xml, teste-tela.xml, teste-concluido.xml e teste-no-app.png. Logs: teste-no-app-suite.log e teste-no-app-build.log. Backup anterior do menu: D:\Desenvolvimento\backups\teste-no-app-2026-10-04.

Nenhum cadastro, regra, atribuição ou geometria de produção foi modificado. A simulação não representa uma coleta realizada. A validação operacional para caminhão e a definição de cobertura real do bairro continuam pendentes.
