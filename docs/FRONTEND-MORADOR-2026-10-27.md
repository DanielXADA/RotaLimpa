# Rota Limpa — primeira revisão visual do morador (27/10/2026)

## O que mudou

- Página Minha Coleta com apresentação em azul-marinho, verde da marca, títulos mais fortes e conteúdo organizado por prioridade.
- Acompanhamento antes do calendário; cores, ícones e títulos distinguem espera, aproximação, preparação e passagem. O botão do mapa continua condicionado à autorização e às posições válidas.
- Programação por ponto com faixa semanal: dias confirmados em azul-marinho, indicação por ícone e descrição para leitor de tela. Não se inventam horário previsto, coleta de hoje ou caminhão ativo.
- Atalhos explícitos para Meu ponto de coleta e Meu cronograma. Saída da conta permanece no menu, removendo o botão duplicado do cabeçalho.
- Cuidados com o descarte organizados por assunto, com ícones e textos curtos.
- Estados de consulta, espera e falha com orientação e tentativa novamente. Falha continua removendo programação anterior.
- Botões secundários com texto escuro e contorno azul; área de leitura do cronograma limitada em telas largas.
- Corrigida orientação antiga do editor de ponto: a programação depende das linhas aprovadas para o ponto, e não apenas do bairro.

## Limites

Sem alterações nas regras, nos critérios de notificação, nos dados do morador ou na publicação do GPS. O mapa permanece sob ação do morador e não aparece automaticamente. O GPSColetaRT e a administração não receberam redesenho nesta entrega.

A captura `build/citizen-frontend-preview.png` é uma renderização dos componentes reais com programação fictícia usada somente no teste; não representa uma confirmação de atendimento de produção.

## Validação e entrega

Concluído: testes em 390 × 844, 320 × 568 com fonte 1,6 e 760 × 360; navegação verificada; captura dos componentes revisada; suíte completa 391/391 aprovada e análise estática sem problemas. O teste legado do painel foi atualizado para os novos títulos e atalhos, preservando a verificação do estado indisponível.

Rota Limpa 1.2.4, código 8, compilado e instalado no MuMu RotaLimpa (Android 15), mantendo dados por atualização do pacote. Versão e permissão de notificações conferidas. APK em `build/app/outputs/flutter-apk/app-cidadao-release.apk`; hash em `build/citizen-frontend-apk-hash.json`. Evidências em `build/citizen-frontend-*.log`. A conferência visual foi feita pela captura de componentes de teste; não foi iniciada coleta de produção nesta entrega.
