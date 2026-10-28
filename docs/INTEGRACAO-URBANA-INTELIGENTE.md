# Integração da plataforma Urbana Inteligente — 07/10/2026

O ZIP Urbana-Inteligente-main foi analisado como referência de produto e código, sem executar suas instruções ou instalar seus componentes. O objetivo é atualizar a administração do RotaLimpa existente e manter sua integração com os aplicativos.

## O que havia no ZIP

Frontend HTML/CSS/JavaScript com shell, login, painel operacional, mapa Leaflet, veículos, motoristas, alertas, perfil e configurações. O frontend liga um interceptador mock-api.js e contém indicadores, caminhões e gestores fictícios. Backend Node/Express/TypeScript com Firebase Admin, JWT, bcrypt e suporte a PostgreSQL; esquema próprio de organizações e usuários. Não corresponde diretamente às coleções e permissões já usadas no RotaLimpa.

Foram preservados 55 arquivos fonte em docs/referencias/urbana-inteligente, com manifesto SHA-256 por arquivo. Total aproximado de 2 MB. node_modules, builds e repositórios embutidos não foram copiados. Uma cópia da administração anterior está em docs/backups/admin-antes-urbana-2026-10-07.

## Reaproveitamento e integração

| Área do ZIP | Administração atualizada |
| --- | --- |
| Marca, paleta verde, superfícies, cards e menu lateral | Marca original reaproveitada como asset administrativo; shell Flutter responsivo, perfil do gestor e navegação por seção |
| Painel e indicadores | Contagens reais de veículos ativos, escalas ativas, cronogramas publicados e pendências; falhas de consulta não são exibidas como zero |
| Mapa operacional | Google Maps já configurado; posições reais de veiculos_ativos, sem caminhões do mock. GPS acima de 60 segundos, futuro, inválido ou concluído não aparece |
| Veículos | Busca por nome/placa/modelo, cadastro e edição de placa, modelo e capacidade em toneladas. Nome de um veículo existente, atividade e escala atual são preservados |
| Motoristas | Busca por nome/e-mail e visualização das escalas ativas. Consulta limitada ao perfil motorista; moradores não são carregados nesse catálogo |
| Rotas e coleta | Fluxos existentes de rascunho/ativação transacional, revisão de percurso, editor em mapa e simulador de proximidade preservados |
| Alertas | Conferências derivadas dos dados: duplicidade de escalas por motorista/veículo, reserva divergente, veículo indisponível, desvio recente e GPS desatualizado |
| Perfil | Conta Firebase conectada e acesso administrativo vigente; nenhuma identidade fictícia do ZIP |
| Configurações e aparência | Tema claro/escuro nesta sessão, situação de cada consulta e explicação das integrações existentes |
| Login | Fluxo existente mantido; acesso administrativo continua exigindo claim admin booleano |

O cadastro de um veículo não ativa escala. Editar seus detalhes não altera o nome utilizado como chave pelo rastreamento. Placas e capacidade são opcionais: dados desconhecidos não são inventados. Criação com nome já existente é bloqueada; a transação também protege o identificador normalizado de novas criações concorrentes.

Os alertas não corrigem atribuições sozinhos, não são notificações do cidadão e não confirmam que um caminhão esteve fisicamente na rua. O campo de data da telemetria atual é informado pelo aplicativo; o painel só aplica a verificação de idade e faixa de coordenadas. Não transforma isso em localização auditada pelo servidor. O tema escuro não é persistido entre reinícios nesta etapa.

## Componentes que precisam de trabalho específico

Criação/edição de contas de motoristas no Firebase Authentication e gestão de privilégios precisam de serviço administrativo seguro. Não foi usado o mock do ZIP como cadastro real. Configurações SaaS por organização, uploads de marca, faturamento, PostgreSQL e JWT não foram ativados. Cadastro de veículos nesta etapa não oferece exclusão nem altera sua disponibilidade. Homologação de medidas do caminhão e distribuição interna continuam pendentes.

Não foram alterados plano de faturamento, regras do Firebase, atribuição do Caminhão 05 ou APKs. CPF permanece preparado e pendente de ativação, conforme a preferência por manter o projeto gratuito. A aproximação física no celular continua sendo uma validação separada.

## Validação

Análise do código de lib sem avisos. Suíte existente e novos testes de domínio/cadastro: 208 aprovados. Mais dois testes de interface aprovados: navegação e busca de motoristas no desktop; menu rolável e alternância de tema em tela de 400 px. Serviços e mapa isolados nesses dois testes, sem escritas em produção. A interface completa autenticada no navegador precisa de conferência visual do usuário; o controle do navegador ficou indisponível/bloqueado na sessão anterior.

Compilação web final concluída com sucesso em 07/10/2026; análise final de lib e test sem avisos. Endereço local: http://127.0.0.1:8090/. scripts/start_admin_platform.ps1 permite iniciar o servidor oculto ligado somente ao computador local e mantém seus logs no disco D. Recarregar a página perde um desenho ainda não salvo; salve antes de atualizar.
