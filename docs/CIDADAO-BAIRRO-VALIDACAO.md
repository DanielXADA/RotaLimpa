# Programação pelo endereço do cidadão — 05/10/2026

Minha Coleta agora usa primeiro o bairro do endereço registrado em usuarios/{uid}/endereco, quando o município é Belém e a UF é PA. O aplicativo não pede novamente esse bairro. A comparação com os cronogramas publicados tolera diferenças de acentos, maiúsculas e espaços.

Perfis sem endereço válido mantêm a escolha manual de bairro e a preferência privada já existentes. O endereço cadastrado não é alterado. Quando não existe publicação correspondente, o aplicativo informa que a programação ainda não está disponível; não atribui a programação de outro bairro. Falhas de consulta continuam distintas da ausência de programação.

## Validação

Análise Flutter sem avisos, 161 testes Flutter e seis testes do serviço CPF aprovados. O teste do painel confirma que o bairro registrado prevalece sobre a preferência manual, encontra São Brás mesmo sem acentos e oculta a seleção repetida. As regras Firestore não foram alteradas nesta etapa; a validação anterior de 43 testes permanece registrada no checklist.

APK recompilado e instalado no MuMu com substituição, preservando sessão e dados. Conferência real: a conta exibiu Canudos, identificado pelo cadastro, e a mensagem de programação indisponível para esse bairro. O painel mostrou “Programação vinculada ao endereço do cadastro.” sem seleção manual. Nenhum endereço, preferência ou cronograma foi modificado para forçar esse resultado.

Evidências: D:\Desenvolvimento\temporarios\cidadao-endereco.xml e cidadao-endereco.png. APK: D:\Desenvolvimento\entregas\rotalimpa\rotalimpa-cidadao-debug.apk.

## Próxima etapa

Acompanhamento e alertas reais permanecem pendentes. A localização atual não substitui o endereço cadastrado nesta implementação. O futuro alerta deverá confirmar o trecho atendido e o avanço do caminhão no percurso; distância em linha reta sozinha não deve disparar aviso. O mapa atual de Belém foi preservado enquanto essa lógica é desenvolvida.
