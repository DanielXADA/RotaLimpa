# Cidadão — validação e revisão do painel (05/10/2026)

> Registro histórico: descrições de contorno municipal, cronograma por bairro e alertas desativados correspondem à versão desta data. O calendário atual é por ponto, o mapa do cidadão não mostra contornos e o acompanhamento operacional possui fluxo próprio. Consulte PROGRAMACAO-POR-PONTO.md e CHECKLIST-EVOLUCAO-OPERACIONAL.md.

O usuário entrou com sua conta existente no aplicativo independente `br.com.rotalimpa.cidadao`. A sessão abriu Minha Coleta; o botão Ver mapa de Belém abriu Google Maps com o contorno municipal e a extensão completa, incluindo distritos e ilhas. Não foram encontrados erros de autorização da chave de mapas nos logs desta conferência.

Evidências: `D:\Desenvolvimento\temporarios\cidadao-logado.xml` e `cidadao-mapa.xml/png`.

## Correções

- Retirados o horário fixo de 19:30 e a afirmação de caminhão ativo, que eram exemplos sem consulta a dados operacionais.
- Programação e localização do caminhão mostram indisponibilidade até haver informação publicada.
- Alertas de proximidade desativados: a antiga chave local não enviava notificações reais.
- Criado cronograma próprio do cidadão com estado de programação ainda não publicada. O botão do painel e o menu usam essa tela, sem consultar escalas privadas do motorista.
- O menu respeita a área do aplicativo mesmo quando a leitura do perfil falha ou está offline.
- Mapa municipal, dicas de descarte e login existente preservados.

## Próxima integração

Preparar a publicação de programação por bairro pela administração. O cidadão deverá consultar uma coleção própria com informações públicas de coleta, sem nomes, e-mails, identificadores de motorista ou detalhes privados da escala. A programação privada de São Brás ainda não é um cronograma público publicado. A previsão de chegada depende da sequência real dos bairros e do acompanhamento da operação.

Nenhuma regra de acesso, perfil, escala, conta ou documento do Firebase foi alterado nesta revisão. O estado indisponível é intencional e não substitui a futura integração real.

## Validação final

Suíte completa com 148 testes aprovada; após a proteção adicional do menu, 15 testes de painel, menu, cronograma e mapa aprovados, incluindo o novo caso de perfil indisponível. Análise sem avisos e APK do cidadão recompilado e instalado com sucesso.

No MuMu, a atualização preservou o login. Confirmados programação indisponível, localização não anunciada como ativa e navegação para o cronograma do cidadão tanto pelo painel quanto pelo menu. O aplicativo foi deixado no painel Minha Coleta. Evidências adicionais: `cidadao-painel-revisado.xml`, `cidadao-cronograma.xml`, `cidadao-menu-revisado.xml` e `cidadao-cronograma-menu.xml`, em `D:\Desenvolvimento\temporarios`.
