# Percursos e acompanhamento por etapas

Implementação inicial de 08/10/2026, mantendo o plano gratuito.

## Entregue no teste controlado

- Editor com pontos de passagem identificados e arrastáveis, linha laranja e ruas vizinhas em cinza.
- Início, aproximação a até 300 m pelo percurso e quase chegada a até 80 m. Os limites são valores iniciais de teste, não previsões de horário.
- Avisos deduplicados pela conta, teste e sessão; quem conecta tarde recebe a etapa atual, sem avalanche de avisos atrasados.
- Mapa aberto somente pelo botão Acompanhar caminhão, disponível na aproximação válida. Caminhão verde, ponto do celular azul e percurso laranja.
- Passagem concluída confirmada em duas amostras distintas, pelo menos 30 m além do ponto; impede reabertura por ruído GPS na mesma sessão.
- GPS antigo, impreciso, associação incerta, rua vizinha ou simulação pausada não libera acompanhamento.

## Cálculo pelas ruas — implementado com autorização

No editor, o administrador marca de 2 a 25 pontos de passagem, na ordem desejada, e toca Calcular pelas ruas. Uma confirmação identifica o destino e o número de coordenadas antes da consulta. O serviço público OSRM (router.project-osrm.org) recebe apenas longitude/latitude dos pontos marcados, sem e-mail, CPF ou identificação de moradores. A resposta GeoJSON gera uma sugestão de traçado; o desenho anterior fica disponível para desfazer. Falhas preservam o desenho original. O traçado deve ser revisto antes de salvar como teste e não homologa as restrições de um caminhão.

Autorização para novos percursos recebida do usuário em 08/10/2026. Os testes automatizados usam respostas simuladas; nenhuma nova coordenada real foi enviada nesta implementação. Documentação do protocolo: https://project-osrm.org/docs/v26.5.0/http

## Próximas etapas operacionais

- [x] Autorizar e implementar o cálculo externo de novos percursos, confirmado por consulta.
- Separar passagens de coleta dos trechos de deslocamento e preservar a ordem/repetição das ruas.
- Vincular o ponto de coleta do endereço cadastrado a uma passagem confiável; não basta o CEP nem a distância em linha reta.
- Integrar as etapas ao painel principal do morador e à telemetria pública mínima do caminhão real.
- Preparar e validar regras de publicação e retirada do acompanhamento antes de qualquer publicação no Firebase.
- Persistir deduplicação entre reinicializações e implementar notificações com o aplicativo fechado.
- Validar em aparelho físico. A etapa entregue funciona com o aplicativo aberto e o código do teste.
