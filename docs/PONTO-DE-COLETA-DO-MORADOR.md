# Meu ponto de coleta

O morador acessa Minha Coleta ou o menu > Meu ponto de coleta, toca na rua ou arrasta o marcador e confirma onde deixa o lixo. O GPS apenas ajuda a posicionar o mapa; não troca o ponto salvo automaticamente. CEP, bairro e cronograma são preservados.

Orientação: marque junto à entrada do imóvel, na rua atendida pelo caminhão, evitando interior da casa, quintal e ruas vizinhas. A leitura GPS precisa ter precisão válida de até 30 m; caso contrário, a escolha manual continua disponível. Seleções fora da malha municipal de Belém são rejeitadas, incluindo a verificação de seus distritos e ilhas.

O endereço do CEP não contém coordenadas no cadastro atual. Portanto não é convertido silenciosamente em um ponto exato: o mapa abre em Belém ou no ponto anteriormente salvo. O morador localiza seu endereço visualmente ou usa o GPS quando estiver no local.

Persistência privada: usuarios/{uid}.endereco.pontoColeta, com versão, coordenadas, origem confirmado_pelo_morador, associação pendente e horário do servidor. A atualização pontual preserva os demais campos do endereço. Somente a própria conta e administradores com acesso ao perfil podem ler esses dados conforme as regras existentes; não é criado um ponto público.

Salvar não aprova cobertura, não dispara notificações e não valida automaticamente o trecho/sentido do caminhão. A integração operacional ainda precisa associar o ponto confirmado a um trecho de coleta e à revisão vigente do percurso, rejeitando ruas vizinhas e trechos de deslocamento. O teste de GPS no MuMu permanece adiado a pedido do usuário.
