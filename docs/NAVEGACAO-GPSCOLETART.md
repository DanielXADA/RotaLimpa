# Navegação visual do GPSColetaRT — primeira versão

O mapa acompanha a posição, gira no sentido do deslocamento e usa uma seta para o caminhão. Os trechos planejados aparecem em azul e os trechos validados em verde. É possível explorar o mapa e retomar o acompanhamento pelo botão centralizar.

O painel mostra uma prévia geométrica da próxima curva e distância restante pelo percurso. Não usa nomes de ruas nem manobras oficiais: os cadastros atuais ainda não possuem essa informação. A prévia é ocultada quando o veículo está fora do percurso ou a posição coincide com passagens distantes do mesmo traçado. Não altera validação da coleta, telemetria, escalas ou alertas do morador. Não recalcula a rota nem envia novas coordenadas a serviços externos.

Próximas etapas: guardar manobras verificadas com o percurso; conferir restrições do caminhão; orientações por voz; suavização e validação em campo. O aviso de fim geométrico não encerra a coleta automaticamente.

Testes: curvas esquerda/direita, distância pelo percurso, curva já ultrapassada, desvio/rua vizinha, cruzamento ambíguo, fim do percurso e pontos repetidos. Verificações adicionais de escala, progresso, simulação e recuperação de sessão.

A aparência no MuMu e o comportamento em rua ainda exigem conferência manual. Nenhum novo cadastro foi criado após a limpeza do Firebase.
