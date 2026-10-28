/// Classe responsável por gerenciar e expor as variáveis de ambiente
/// injetadas via `--dart-define-from-file=.env` ou `--dart-define`.
class Env {
  static const cpfLoginEndpoint = String.fromEnvironment(
    'CPF_LOGIN_ENDPOINT',
    defaultValue:
        'https://southamerica-east1-rota-limpa-gps.cloudfunctions.net/cpfLogin',
  );
  Env._();

  // Firebase Web
  static const String firebaseApiKeyWeb = String.fromEnvironment(
    'FIREBASE_API_KEY_WEB',
    defaultValue: 'AIzaSyCdtzAe8pDKjBJ73jbu5Sd4_02nWuh1m5c',
  );

  static const String firebaseAppIdWeb = String.fromEnvironment(
    'FIREBASE_APP_ID_WEB',
    defaultValue: '1:28747625167:web:0c118781a33c65d8b4fdba',
  );

  static const String firebaseAuthDomain = String.fromEnvironment(
    'FIREBASE_AUTH_DOMAIN',
    defaultValue: 'rota-limpa-gps.firebaseapp.com',
  );

  // Firebase Android
  static const String firebaseApiKeyAndroid = String.fromEnvironment(
    'FIREBASE_API_KEY_ANDROID',
    defaultValue: 'AIzaSyDedjeDsdM09l8AKSq2nzdVw6_2k66xxJU',
  );

  static const String firebaseAppIdAndroid = String.fromEnvironment(
    'FIREBASE_APP_ID_ANDROID',
    defaultValue: '1:28747625167:android:6e8b4a07b3e89987b4fdba',
  );

  // Firebase iOS
  static const String firebaseApiKeyIos = String.fromEnvironment(
    'FIREBASE_API_KEY_IOS',
    defaultValue: 'AIzaSyAOBjSM3e8oYJBavlwJEXs2JJXq9Co6C7c',
  );

  static const String firebaseAppIdIos = String.fromEnvironment(
    'FIREBASE_APP_ID_IOS',
    defaultValue: '1:28747625167:ios:08ecc4c940dfa8a6b4fdba',
  );

  static const String iosBundleId = String.fromEnvironment(
    'IOS_BUNDLE_ID',
    defaultValue: 'com.example.coletaGps',
  );

  // Firebase Common
  static const String firebaseProjectId = String.fromEnvironment(
    'FIREBASE_PROJECT_ID',
    defaultValue: 'rota-limpa-gps',
  );

  static const String firebaseMessagingSenderId = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
    defaultValue: '28747625167',
  );

  static const String firebaseStorageBucket = String.fromEnvironment(
    'FIREBASE_STORAGE_BUCKET',
    defaultValue: 'rota-limpa-gps.firebasestorage.app',
  );
}
