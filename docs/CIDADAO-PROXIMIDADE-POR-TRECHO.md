# Aproximação do caminhão por trecho — 05/10/2026

## Estado

Implementada a regra de domínio em lib/features/citizen/domain/collection_approach.dart. Ainda não está conectada a dados reais nem às notificações. O aplicativo instalado, o mapa de Belém, o cronograma automático pelo cadastro, os logins e as regras de produção permanecem como antes. Não foram criadas dependências, serviços pagos ou publicações de dados.

## Critérios implementados

Uma passagem da rua tem identidade própria, identidade da rua, revisão do percurso, geometria dirigida e indicação de coleta. Repetições na mesma rua devem usar identidades de passagem distintas. Posições do cidadão e do caminhão precisam de associação confirmada à mesma passagem e revisão; aproximação por raio ou sem identidade da rua não basta.

O cálculo projeta as posições no traçado e mede a distância restante pelo caminho. Exige duas posições ordenadas do caminhão na mesma sessão, movimento adiante superior à incerteza GPS e cidadão à frente. Não libera aviso em deslocamento contrário, parado, depois da passagem, em trecho de deslocamento sem coleta, em sessões diferentes ou geometria ambígua que volta sobre si.

Parâmetros iniciais conservadores, destinados a validação: aviso até 300 m pelo caminho, posições com até 30 segundos, intervalo entre amostras do caminhão até 20 segundos, precisão GPS positiva até 15 m e posição mais sua incerteza dentro de corredor de 20 m. Esses valores não são promessa de ausência de erros GPS; precisam de validação em campo. Geometria deve representar trechos curtos locais, não o município inteiro.

A primeira versão somente aceita aproximação dentro da mesma passagem de rua. Isso reduz ambiguidades e pode avisar mais tarde quando o caminhão se aproxima antes de uma esquina. Não há estimativa de minutos. O controle de duplicados é em memória, por sessão/revisão/passagem; persistência será necessária para impedir repetição após reinício e para respeitar troca de conta.

## Validação e integração pendente

Nove testes específicos aprovados: aproximação válida, rua paralela e desvio, GPS inválido/antigo/futuro, reverso/parado/ruído, distância pelo caminho e passagem concluída, sessão/revisão/passagem incompatíveis, retorno ambíguo, geometria insuficiente e duplicados. Nenhum alerta ou localização fictícia foi exibido ao cidadão.

Para ativar o recurso de ponta a ponta ainda é necessário:

1. Cadastrar passagens de rua e geometria com identidade e revisão, distinguindo coleta de deslocamento. A rota de São Brás continua sendo de teste; Canudos ainda não tem programação publicada.
2. Confirmar o ponto do cidadão com localização atual e associação confiável à rua. CEP e nome do logradouro sozinhos não localizam com segurança o imóvel. Não geocodificar nem atribuir silenciosamente uma coordenada presumida.
3. Produzir uma fonte específica de acompanhamento para o cidadão, com dados mínimos, precisão, horário, sessão e passagem confirmada. Não abrir leitura de veiculos_ativos: essa coleção contém informações privadas do motorista. As regras atuais continuam restringindo esses dados.
4. Testar regras e fluxo do produtor ao cidadão, incluindo telemetria perdida, troca de percurso, rua paralela, cruzamentos, reinício e coleta concluída.
5. Integrar aviso com autorização do usuário, persistência por conta e sessão e mapa temporário após alerta válido. Definir estratégia de segundo plano separadamente: esta regra local não fornece entrega com aplicativo fechado.

A interface de notificações permanece indisponível até existir essa integração validada. Cadastro automático do bairro e login por e-mail continuam funcionando; CPF permanece preparado sem ativação por escolha de manter o projeto gratuito.

Verificação completa desta etapa: análise Flutter sem avisos e 170 testes do aplicativo aprovados. Não houve alteração de interface que exigisse reinstalação do APK.
