# Consolidação da programação — 24/10/2026

## Entrega

- Página administrativa Programação por ponto, com consulta ao servidor em páginas de 20 vínculos.
- Calendário oficial exclusivamente pelas linhas aprovadas do ponto; tela de cronograma e página principal do morador compartilham o componente e serviço.
- Referências por bairro preservadas em acesso secundário. Seus dados não foram apagados nem convertidos automaticamente em atendimento.
- Retirada a assinatura global de cronogramas por bairro do painel administrativo. O indicador correspondente passou a mostrar percursos liberados.
- Falhas posteriores à carga do calendário ocultam os dias antigos; botão Tentar novamente disponível.
- Versão preparada: Rota Limpa 1.1.1, código Android 3. GPSColetaRT instalado/distribuído anteriormente não foi substituído nesta etapa.

## Validação

345 testes Flutter aprovados, incluindo dez novos casos de calendário, cancelamento, vigência, divergência de dias/revisão, espera por motorista, paginação, consulta indisponível, múltiplas linhas e erro após carregar dias. Análise estática sem problemas. Compilação web administrativa e publicação de Hosting concluídas.

APK release do cidadão concluído às 00h13 (UTC−3), conferido pelo manifesto: `br.com.rotalimpa.cidadao`, versão `1.1.1`, código `3`, Android mínimo API 24 e alvo API 36. Arquivo: `build/app/outputs/flutter-apk/app-cidadao-release.apk` (84.806.558 bytes). SHA-256: `F557AF0D63CE723924B408FC98C280907AFF1769505912BF7DA1F9B38D2393D3`. Nenhum dispositivo ADB conectado durante a conferência final; instalação e ensaio em aparelho físico ainda pendentes. O APK anterior foi preservado no arquivo externo antes da substituição local.

## Auditoria online somente leitura

Conferência na página autenticada em 24/10/2026, 00h06 (UTC−3), sem gravar registros:

| Vínculo | Resultado |
| --- | --- |
| `4djKtfwgEqXadNnsxRLD_etapa_1` | Catálogo, calendário e escala consistentes; dias cadastrados de segunda a domingo; uma autorização registrada. Não confirma execução nem recebimento de alertas. |
| `cbDQcCSE35LtERR0tDW7_etapa_1` — TERMINAL-01:LINHA-01 | Calendário ausente/divergente e escala ausente/inativa/divergente; revisar antes de reutilizar. |
| `t0JqMkJ7oChp259oB5JK_etapa_1` — TERMINAL-01:LINHA-02 | Calendário ausente/divergente e escala ausente/inativa/divergente; revisar antes de reutilizar. |

Referências por bairro abriram corretamente e não continham registros na consulta. Os dois vínculos pendentes foram preservados: o diagnóstico não permite concluir que o atendimento anterior deva ser reativado ou substituído. Nenhum novo morador foi associado e nenhuma programação foi alterada automaticamente.

Evidência local: `build/programacao-por-ponto-online.png`.

## Próximos pontos

O cancelamento de escalas reivindicadas sem veículo foi corrigido na etapa seguinte, com regras e interface publicadas. Validação e limites em CANCELAMENTO-ESCALAS-2026-10-24.md. Reparo automático de associações antigas continua pendente de uma prévia por morador e percurso.
