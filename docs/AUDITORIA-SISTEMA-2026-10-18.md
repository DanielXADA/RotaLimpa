# Auditoria integral do Rota Limpa

Data: 18/10/2026  
Escopo: aplicativo do morador, GPSColetaRT, plataforma administrativa web, serviço de login por CPF, regras do Firestore, builds e configuração local.

## Resultado executivo

O núcleo funcional está consistente e possui boa cobertura automatizada para os contratos mais sensíveis: identidade por UID, escalas, reservas, percurso, retomada offline, alertas por rua/sentido, canal público mínimo e planejamento de frota. A auditoria encontrou regressões reais no painel do morador, falhas de comportamento seguro na identificação do perfil, duas vulnerabilidades transitivas no backend, permissões Android excessivas e riscos de publicação/configuração. Os problemas corrigíveis sem migração de produção foram corrigidos.

Validações finais:

- `flutter analyze`: nenhum erro, aviso ou lint.
- Flutter: 313 testes aprovados.
- Regras do Firestore: 104 testes aprovados em sete conjuntos, usando o emulador.
- Serviço de login por CPF: 6 testes aprovados.
- Dependências Node de produção: 0 vulnerabilidades após atualização.
- Builds: Rota Limpa Android, GPSColetaRT Android e Administração web compilados em modo release.
- APK Rota Limpa: pacote `br.com.rotalimpa.cidadao`, versão `1.1.0 (2)`, sem localização em segundo plano, serviço contínuo ou `WAKE_LOCK`.
- APK GPSColetaRT: pacote `br.com.rotalimpa.caminhao`, versão `1.1.0 (2)`, com as permissões de localização contínua necessárias ao rastreamento.

O navegador bloqueou a leitura direta do Cloud Shell por uma permissão salva. Por isso, o identificador do ruleset ativo não foi reconferido ao vivo nesta auditoria. Nenhum dado operacional ou regra de produção foi modificado.

## Correções aplicadas

### Estabilidade do morador

- Corrigida a inicialização direta do Firebase no cartão de programação, que derrubava cinco testes e podia quebrar a tela durante inicialização incompleta.
- Adicionados estado de carregamento e mensagem explícita de indisponibilidade.
- Restaurado o acesso **Ver mapa de Belém**, removido durante a troca para programação automática por ponto.
- Protegidos os cartões complementares contra acesso prematuro ao Firebase.

### Autenticação e cadastro

- O sistema deixou de presumir que uma conta é de cidadão quando não consegue consultar seu perfil. O acesso agora falha de forma fechada e oferece nova tentativa.
- Perfil ausente também impede o roteamento automático.
- O cadastro preserva a senha exatamente como digitada; espaços deixaram de ser removidos silenciosamente.
- Se a criação do perfil no Firestore falhar depois da criação no Firebase Auth, o sistema tenta remover a conta incompleta para evitar login órfão.
- Mensagens internas de exceção deixaram de ser exibidas ao cidadão.
- O endpoint oficial de login por CPF passou a existir nos builds comuns e no exemplo de ambiente.
- A opção **Esqueceu a senha?** agora envia a recuperação pelo Firebase quando um e-mail válido é informado.

### Segurança e privacidade

- Atualizada a cadeia Node do serviço CPF: duas vulnerabilidades moderadas transitivas foram eliminadas.
- Removida do código Android a chave de Maps usada como fallback; ela agora fica em configuração local ignorada pelo controle de versão ou em variável de ambiente/Gradle.
- O aplicativo do morador não solicita mais localização em segundo plano, serviço de localização contínua ou `WAKE_LOCK`. A localização precisa continua disponível quando o morador define seu ponto.
- O deploy padrão do Firebase deixou de apontar para o `firestore.rules` antigo. Isso impede que uma publicação geral acidental substitua as regras incrementais atualmente usadas.

### Web, manutenção e distribuição

- Corrigida a estrutura HTML da administração.
- A API JavaScript do Google Maps passou a usar carregamento assíncrono recomendado.
- Corrigidos nome, descrição, cores e orientação do manifesto web.
- Atualizadas 13 dependências compatíveis, sem migração de versão principal.
- Incrementada a versão para `1.1.0+2`.
- Criado README com produtos, builds, testes e fluxo seguro de regras.

## Pontos fortes confirmados

- Administração exige claim `admin` e operações sensíveis exigem reautenticação recente.
- Motorista, veículo e linha possuem reservas atômicas que impedem dupla atribuição.
- O motorista lê somente as próprias rotas por UID; e-mail não substitui identidade.
- Telemetria pública contém somente o conjunto mínimo permitido e expira.
- Moradores sem associação não consultam posição do caminhão nem catálogo da frota.
- Alertas validam rua, passagem, revisão, sentido, precisão, idade do GPS e progresso; rua paralela e ponto já ultrapassado não disparam.
- Simulações não gravam telemetria ou histórico de coleta real.
- Encerramentos sobrevivem a falhas de rede e evitam duplicidade.
- Planejamento de frota é privado da administração e imutável após criação.

## Pendências e recomendações priorizadas

### Prioridade alta

1. **Assinatura Android de produção.** Os APKs release ainda usam a chave de desenvolvimento. Criar um keystore de produção protegido, guardar as senhas fora do projeto e configurar `android/key.properties` antes da distribuição oficial.
2. **Restringir chaves Google.** A chave web precisa aceitar somente os domínios oficiais. As chaves Android devem ser limitadas aos pacotes `br.com.rotalimpa.cidadao` e `br.com.rotalimpa.caminhao` e aos certificados SHA-1/SHA-256 corretos. Chaves Firebase de cliente são identificadores públicos, mas também devem receber as restrições aplicáveis.
3. **Notificações com aplicativo fechado.** Os alertas atuais em primeiro plano estão corretos. Para alertas reais com o app fechado será necessário FCM, uma função de backend idempotente e registro/revogação de tokens por dispositivo. A decisão de proximidade não deve depender apenas do celular do morador.
4. **Proteção do CPF.** O CPF normalizado ainda serve como campo de busca no perfil. Migrar para um índice separado e restrito, preferencialmente com HMAC do CPF, mantendo o documento do cidadão sem consulta ampla por identificador pessoal.
5. **Controle de versão.** A pasta auditada não é um repositório Git. Inicializar um repositório privado, registrar o estado validado e usar branches/revisão antes das próximas mudanças reduz muito o risco de perda e regressão.
6. **Espelho verificável das regras ativas.** Continuar usando patches seguros, mas exportar e arquivar a fonte completa do ruleset após cada publicação. O rascunho `firestore.rules` não representa sozinho o ambiente atual.

### Prioridade média

1. **Separar arquivos grandes.** Há telas e serviços entre 500 e 1.200 linhas. Priorizar `tracking_cubit.dart`, `admin_workspace_screen.dart`, `neighborhood_course_service.dart`, `admin_neighborhood_course_screen.dart` e `admin_collection_alert_review_screen.dart`. Extrair casos de uso e componentes reduz regressões.
2. **Encerrar o modelo legado de cronograma.** A administração ainda mantém `cronogramas_publicos` por bairro, enquanto o fluxo principal do cidadão usa `programacao_pontos` derivada das linhas. Definir uma única fonte oficial e migrar/remover o cartão legado evita duas verdades concorrentes.
3. **Observabilidade.** Adicionar Crashlytics ou serviço equivalente, métricas de falha de GPS/publicação e eventos sem CPF, e-mail, coordenada exata ou token. Hoje falhas importantes dependem de relato manual.
4. **Serviços cartográficos públicos.** OSRM, Overpass, BrasilAPI e ViaCEP não oferecem SLA para a operação. Manter fallback e cache, controlar frequência e preparar um provedor próprio/contratado antes do uso em escala.
5. **Migração de dependências principais.** Firebase Flutter, `package_info_plus`, `equatable` e outros têm versões principais novas. Fazer uma migração isolada, com testes e staging. Não misturar com mudanças de regra ou operação.
6. **Gradle/AGP.** Flutter já avisa que Gradle 8.14 e AGP 8.11.1 perderão suporte futuramente. Planejar atualização conjunta para Gradle 9.1+ e AGP 9.0.1+.
7. **Testes em dois aparelhos.** Automatizar um ensaio com GPSColetaRT e Rota Limpa em dispositivos separados, cobrindo perda de rede, app em segundo plano, troca de motorista, pausa, desvio e passagem pelo ponto.

### Prioridade baixa

1. Configurar o bundle iOS definitivo ou remover o alvo iOS enquanto não for suportado.
2. Gerar APKs divididos por arquitetura ou Android App Bundle para reduzir o artefato atual de aproximadamente 64 MB.
3. Adicionar cabeçalhos de segurança no hosting web, incluindo CSP compatível com Flutter/Google Maps, HSTS e política de referência.
4. Criar CI para análise, testes Flutter, testes Node, emulador do Firestore e builds por produto.

## Procedimento recomendado para a próxima etapa

1. Criar assinatura Android de produção e restringir as chaves Google.
2. Criar repositório privado e registrar esta versão validada.
3. Definir staging Firebase separado da produção.
4. Implementar FCM para alertas com aplicativo fechado.
5. Migrar CPF para índice protegido.
6. Consolidar cronograma por bairro e programação por ponto em uma fonte oficial.
7. Só então iniciar a migração principal de FlutterFire/Gradle.

## Artefatos gerados

- `C:\Users\edwar\Downloads\Rota-Limpa-1.1.0.apk`
- `C:\Users\edwar\Downloads\GPSColetaRT-1.1.0.apk`
- `C:\Users\edwar\Downloads\Rota-Limpa-Administracao-1.1.0.zip`
- Backup anterior à auditoria: `C:\Users\edwar\Downloads\RotaLimpa-codigo-antes-auditoria-20261018-2.zip`

Os hashes SHA-256 foram calculados após a cópia dos artefatos para permitir conferência de integridade.

