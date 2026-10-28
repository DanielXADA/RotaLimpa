# Planejamento diário da frota por área

## Objetivo

Reutilizar uma malha revisada de bairros e distribuir a coleta entre a quantidade de caminhões escolhida para a operação do dia. Trocar de dois para três caminhões recalcula a divisão, mantendo a cobertura dos pontos e evitando atribuir o mesmo trecho de coleta a dois veículos. Uma rua pode ser compartilhada como deslocamento necessário.

## Checklist

### 1. Base e distribuição inicial

- [x] Reaproveitar limites, ruas, sentidos e bloqueios do gerador existente.
- [x] Permitir propostas para um a seis caminhões, com setores não vazios.
- [x] Dividir trechos consecutivos do percurso de referência, aproximando a distância de coleta por veículo.
- [x] Gerar conexões individuais respeitando o grafo dirigido e os trechos bloqueados.
- [x] Distinguir coleta exclusiva de deslocamento, inclusive quando uma conexão atravessa outro setor.
- [x] Conferir cobertura integral e ausência de coleta duplicada antes de exportar os rascunhos.
- [x] Mostrar cores e distâncias de coleta/deslocamento por veículo.
- [x] Preservar todas as etapas e os indicadores de coleta/deslocamento ao abrir no editor.
- [x] Preservar a geração existente para um caminhão.
- [x] Validar divisão, continuidade, conexão compartilhada e rejeição de cobertura incompleta em testes locais.
- [x] Conferir o algoritmo na malha real de Cremação com dois e três caminhões.
- [ ] Conferir propostas com bairros reais e revisão operacional de acessos/manobras.

### 2. Refinar a qualidade dos percursos

- [x] Comparar ordem do percurso e divisões geográficas de oeste/leste e sul/norte.
- [x] Refinar o equilíbrio considerando conexões de ida/retorno, não só distância de coleta.
- [x] Permitir escolher entre equilibrar os percursos individuais e reduzir a distância total da frota.
- [ ] Refinar fronteiras entre setores e reduzir cruzamentos além das três estratégias iniciais.
- [ ] Estimar tempo de coleta por trecho com dados operacionais e trânsito compatível.
- [ ] Incorporar restrições de conversão, lados atendidos e visitas nos dois sentidos.
- [ ] Usar posição real do terminal e destino de descarregamento.
- [ ] Incorporar capacidade útil, estimativas de volume/peso e viagens para descarregar.
- [ ] Comparar soluções por cobertura, maior jornada individual e deslocamento total, sem prometer ótimo global.

### 3. Operação administrativa

- [ ] Registrar modelos de cobertura reutilizáveis separados da execução diária.
- [ ] Selecionar data, terminal, bairros, caminhões e motoristas cadastrados.
- [ ] Persistir o plano e suas versões, com os setores e etapas de cada caminhão.
- [x] Preparar salvamento integral de rascunhos imutáveis, com setores, geometria e etapas ordenadas.
- [x] Criar lista administrativa para retomar as etapas de planos salvos.
- [x] Testar confirmação recente, isolamento administrativo e salvamento sem registros parciais.
- [ ] Publicar as regras de rascunhos da frota e validar o salvamento na conta administrativa real.
- [ ] Relacionar novas versões a planos anteriores e revalidar ajustes antes da atribuição.
- [ ] Compatibilizar setores diários com linhas e reservas existentes, sem reservar a mesma linha para dois veículos.
- [ ] Permitir ajustes manuais e validar novamente cobertura/duplicações depois deles.
- [ ] Publicar todas as escalas do plano de forma protegida e consistente, com senha administrativa e auditoria.
- [ ] Impedir sobreposição de motorista/caminhão e tratar cancelamento/substituição do plano.

### 4. Aplicativos e validação integrada

- [ ] Entregar ao GPSColetaRT apenas as etapas do veículo/motorista confirmado para o dia.
- [ ] Manter deslocamentos sem registro de coleta e sem alertas indevidos.
- [ ] Recalcular atendimento do ponto do morador quando o setor/linha mudar.
- [ ] Preservar o calendário por dias atendidos, independentemente de qual caminhão execute a coleta.
- [ ] Validar os avisos de início, aproximação, chegada e passagem com operação de dois e três caminhões.
- [ ] Validar falhas, troca de plano e retomada sem repetir avisos ou coletar novamente pontos concluídos.

## Usar a primeira etapa

Na plataforma, abra Gerar percurso por bairros, carregue as ruas, revise bloqueios e escolha início/fim. Escolha a quantidade de caminhões e gere a proposta. Cada veículo tem uma cor; roxo significa deslocamento. Revise cada etapa no editor antes de salvar. Os números de veículos representam posições no planejamento, não veículos cadastrados já atribuídos.

Para mais de um caminhão, escolha a prioridade da distribuição. **Equilibrar percursos entre caminhões** reduz o maior trajeto individual completo. **Reduzir distância total da frota** reduz a soma de todos os percursos. O critério secundário resolve empates. A tela informa a estratégia escolhida e compara o resultado com a divisão inicial.

Esta versão não cria cadastros, linhas ou escalas no Firebase automaticamente. Os rascunhos continuam sujeitos às revisões e confirmações existentes. Alterar a geometria no editor pode invalidar a divisão de trabalho e exige nova conferência.

### Salvamento do plano completo

O botão **Salvar plano completo da frota** prepara um rascunho em `planos_frota`, com as etapas na subcoleção `etapas`. A gravação usa um único lote: se uma etapa for rejeitada, nenhum documento do lote é salvo. A confirmação usa a senha da conta administrativa. Há limite de 6 setores, 60 etapas por setor e limites preventivos de tamanho. Cobertura incompleta, coleta duplicada e interrupções do traçado impedem o salvamento.

Em **Percursos → Planos da frota**, a administração pode consultar o rascunho e abrir cada etapa no editor. A revisão salva uma cópia como percurso; não modifica o plano original nem confirma a cobertura de uma cópia alterada. Os planos ainda não atribuem caminhões, motoristas, linhas ou datas. A comparação com versões anteriores e a publicação conjunta de escalas ficam para a etapa seguinte.

**Estado de ativação em 10/10/2026:** implementação e regras testadas localmente; publicação no Firebase pendente. O usuário autorizou a publicação e a liberação do acesso, mas a revisão automática continuou negando o Cloud Shell devido a uma preferência salva do navegador. Remover esse bloqueio é necessário para retomar a publicação; não é preciso repetir a autorização do escopo. Enquanto as regras não forem publicadas, a plataforma informa a indisponibilidade de consulta/salvamento antes de solicitar senha, preservando a proposta na tela. Não se confirmou gravação real em produção. A versão web final foi compilada e o servidor da porta 8090 está ativo.

Foram aprovados 37 testes Flutter de geração/serialização e 6 testes de acesso no emulador, incluindo lote de 360 etapas e rejeição integral de um lote com etapa inválida. A análise dos arquivos alterados não encontrou problemas. As regras limitam os rascunhos à administração, exigem autenticação recente para criação e preservam os originais sem alterações posteriores.

Para publicar, use `scripts/publish_fleet_plans.py` junto com `firestore.fleet-plans.patch.rules` na mesma pasta do Cloud Shell. Execute primeiro sem flags: o script busca a fonte atualmente publicada, acrescenta apenas o novo bloco, compila e salva a base/candidata para revisão. Depois da autorização e revisão, execute com `--publish --expected-base-sha256 HASH` usando o hash exibido. O script rejeita uma base alterada durante o processo e verifica a versão publicada. Não publique `firestore.rules` local como substituição das regras atuais.

## Método e limites

O sistema gera um percurso de referência completo e agrupa seus trechos de coleta em blocos consecutivos, equilibrando aproximadamente suas distâncias. Em seguida, recalcula cada percurso usando os demais trechos apenas como conexões. O conjunto só fica completo quando cobre todos os trechos obrigatórios uma vez e todos os caminhões conseguem chegar ao fim escolhido.

O refinamento compara também agrupamentos geográficos ordenados de oeste a leste e de sul a norte. Cada alternativa é conectada e validada no mesmo grafo dirigido. A escolha prioriza o menor **maior trajeto individual completo**, incluindo deslocamento e retorno; empates são resolvidos pela menor distância total da frota. Uma redução do maior trajeto pode aumentar a distância total: os valores devem ser comparados antes da aprovação. A ordem do percurso permanece como referência de comparação e não é descartada quando as outras alternativas pioram esse critério.

São três estratégias heurísticas, não uma busca exaustiva. Percursos calculados para o mesmo conjunto de trechos são reaproveitados durante a comparação para evitar trabalho repetido. Não há estimativa de minutos enquanto os parâmetros operacionais não forem definidos.

Com a prioridade de distância total, a ordem dos critérios é invertida: soma dos percursos primeiro, maior trajeto individual depois. O critério principal não piora em relação à divisão inicial, com tolerância de um centímetro apenas para comparação numérica. Isso não garante o melhor resultado entre todas as divisões possíveis.

É uma heurística inicial: não garante o menor tempo total nem o melhor fluxo global. A partição aproxima a distância de coleta por veículo e a comparação considera os percursos completos, sem estimativa inventada de carga ou duração. Há limite de seis caminhões nesta versão e cada trecho continua sendo uma unidade indivisível. As dimensões de referência do caminhão não dispensam conferência de acesso.

## Validação inicial — 10/10/2026

Os 33 testes dirigidos passaram. Na consulta real de Cremação, com prioridade de ruas/travessas/avenidas e início/fim no mesmo nó da malha, os 382 trechos de coleta foram distribuídos sem duplicação:

| Caminhões | Distância de coleta por caminhão | Deslocamento total da frota |
|---|---|---|
| 2 | 9,00 km / 9,00 km | 23,29 km |
| 3 | 6,01 km / 5,96 km / 6,03 km | 29,58 km |

O teste valida divisão e cobertura, não a operação física nem a melhor solução possível. Mais caminhões reduziram a coleta individual, mas aumentaram o deslocamento total nesta proposta. O terminal real e o equilíbrio por tempo permanecem pendentes. Nenhuma escala foi publicada nessa validação.

### Comparação de estratégias

Na conferência real seguinte, priorizando o maior percurso individual, a divisão sul/norte reduziu o maior trajeto de 23,20 para 22,47 km com dois caminhões e de 18,61 para 17,16 km com três. A distância total aumentou, respectivamente, de 41,30 para 43,46 km e de 47,58 para 48,32 km. Isso motivou oferecer as duas prioridades explicitamente.

Os 34 testes locais passaram, incluindo os dois critérios e suas condições de desempate. A tentativa posterior de conferir ambos novamente online foi interrompida por indisponibilidade do Overpass (HTTP 504), antes de gerar as propostas. Não foi usada uma malha incompleta para contornar essa falha.
