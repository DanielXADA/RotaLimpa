# Separação dos produtos — primeira etapa

O código permanece em um único projeto Flutter, com Firebase, autenticação, modelos, mapas e serviços compartilhados.

## Entradas

- `lib/main.dart`: aplicação atual compatível, preservada.
- `lib/main_driver.dart`: aplicativo do caminhão; telas do motorista e cadastro público bloqueado.
- `lib/main_citizen.dart`: aplicativo do cidadão; painel, mapa municipal e cronograma.
- `lib/main_admin.dart`: plataforma administrativa web; consulta de veículos, escalas e percursos.

A administração exige a claim Firebase `admin: true`. Um campo de perfil ou e-mail não concede acesso. Contas sem permissão recebem uma mensagem e podem trocar de conta. As regras existentes do Firestore continuam sendo a barreira de autorização no servidor. Nenhuma conta recebeu permissão nova nesta etapa.

## Execução

Após carregar `D:\Desenvolvimento\ambiente.ps1`:

```powershell
flutter run --flavor caminhao -t lib/main_driver.dart
flutter run --flavor cidadao -t lib/main_citizen.dart
flutter run -d chrome -t lib/main_admin.dart
```

## Limites desta entrega

Atualização de 05/10: os identificadores próprios foram registrados e as variantes Android foram configuradas. Consulte `docs/IDENTIDADES-ANDROID.md`. Os APKs da primeira etapa usavam o mesmo pacote; devem ser substituídos pelas novas compilações. O aplicativo atual não foi desinstalado nem teve seus dados apagados.

A administração começa em modo de consulta. Cadastro e alteração de escalas ficam para a próxima etapa, com validação dos vínculos entre motorista, veículo e percurso. Não foram modificados dados ou regras em produção.

Os indicadores demonstrativos do painel do cidadão ainda precisam ser conectados às escalas e à telemetria real. A separação dos produtos não torna esses indicadores reais automaticamente.

## Validação desta etapa

- 144 testes Flutter passaram (incluindo isolamento das telas, cadastro por produto e claim administrativa).
- Análise do código sem avisos.
- Compilação Android concluída para as entradas do cidadão e do caminhão.
- Compilação web concluída para a administração.
- Prévia local: http://127.0.0.1:8090 (resposta HTTP 200; somente enquanto o servidor desta sessão estiver ativo).
- APKs de desenvolvimento: `D:\Desenvolvimento\entregas\rotalimpa\rotalimpa-cidadao-debug.apk` e `rotalimpa-caminhao-debug.apk`.
- MuMu estava desligado durante a conferência; nenhuma instalação foi realizada. A validação visual dessas entradas no emulador fica pendente.
- A consulta real administrativa requer uma conta com claim autorizada. Nenhuma permissão foi concedida nesta etapa.
- A compilação Android informa manutenção futura do Gradle/AGP e ferramentas SDK. Compilou com as versões atuais; atualização deve ser feita em etapa própria, com regressão.

