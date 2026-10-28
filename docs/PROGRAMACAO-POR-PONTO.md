# Programação por ponto e lado da coleta

## Fonte oficial — consolidação de 24/10/2026

O painel e a tela Cronograma de Coleta do morador utilizam o mesmo componente e o mesmo serviço de programação por ponto. A alternativa de calendário por bairro foi removida dessa tela, inclusive nos pontos de entrada usados pelos testes.

Na administração, Programação por ponto lista os vínculos aprovados com dias, vigência, autorizações registradas e consistência com o calendário e a escala. A consulta é paginada em até 20 vínculos, executada ao abrir/atualizar a página e não altera o banco. Uma linha consistente não comprova atendimento de todos os pontos nem entrega de alertas: use o diagnóstico individual para conferir geometria, lado e execução.

O antigo cadastro de cronogramas é acessado como Referências por bairro. Seus dados foram preservados, mas não determinam dias de coleta no aplicativo atual e não aprovam pontos ou notificações. Não houve migração automática por proximidade nem aprovação em lote de cadastros antigos.

Escala cancelada, dias divergentes ou vínculo expirado aparecem como pendência na administração. O acesso do cidadão ao resumo continua condicionado pelas regras existentes à escala ativa, vínculo e revisão válidos. No app, uma falha de consulta oculta os dias antigos e permite tentar novamente; não é exibida como um calendário confirmado.

## Histórico da implementação

Implementação de 09/10/2026.

O Rota Limpa reúne os dias das linhas aprovadas que atendem o ponto de coleta salvo, sem repetir dias. Cada linha conserva suas próprias passagens. Ao aprovar o catálogo na administração, um e-mail seleciona um morador; sem e-mail, são considerados os moradores ativos com ponto salvo. Novos cadastros ou mudanças de ponto exigem nova aprovação administrativa nesta versão gratuita.

Cada trecho pode atender ambos os lados, a direita ou a esquerda, considerando o sentido em que foi desenhado. Ida e volta devem ser cadastradas como passagens distintas. Um ponto muito próximo ao centro da rua não permite determinar um lado com segurança. Trechos antigos continuam atendendo ambos os lados até serem revisados.

O GPSColetaRT acompanha a ordem dos trechos e não volta a selecionar trechos concluídos. O morador deixa de receber avisos depois da passagem confirmada no seu ponto. O catálogo de ruas vizinhas permanece necessário; progresso não substitui a identificação da rua. O acompanhamento ainda exige o aplicativo aberto e GPS recente e preciso. Localização simulada não libera alertas operacionais.

Limitações: até 16 associações por morador; aprovação com uma escala ativa para o percurso; validade do vínculo deve ser renovada; associação em lote usa transações individuais; o índice de progresso ainda não é persistido para recuperação após encerramento do aplicativo do motorista.

Validação: análise estática sem problemas; 46 testes do aplicativo aprovados; 9 testes de regras aprovados, incluindo acesso restrito ao próprio ponto, cancelamento, mudança de ponto e calendário fora do dia da coleta. Não foi comprovada entrega de alerta em percurso real nesta etapa.

As regras candidatas foram compiladas no Firebase sem problemas. Publicação autorizada e verificada: projects/rota-limpa-gps/rulesets/ebe94109-41d7-4fbe-926f-ce137ee80172. SHA256 da candidata completa: a9e3e297b12f62536cbfe1e79270b429b17843c4998876b01a81f302740d38c8.

