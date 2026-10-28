import 'dart:async';
import '../widgets/citizen_splash.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../firebase_options.dart';
import 'app_widget.dart';
import 'product_scope.dart';

Future<void> bootstrap(AppAudience audience) async {
  WidgetsFlutterBinding.ensureInitialized();
  final splashTime = Stopwatch();
  final showsProductSplash =
      audience == AppAudience.citizen || audience == AppAudience.driver;
  if (showsProductSplash) {
    final visible = Completer<void>();
    runApp(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: CitizenSplash(
          onVisible: visible.complete,
          assetPath: audience == AppAudience.driver
              ? 'assets/images/splash_caminhao.png'
              : 'assets/images/splash_cidadao.png',
          semanticLabel: audience == AppAudience.driver
              ? 'GPSColetaRT'
              : 'Rota Limpa',
        ),
      ),
    );
    // Conta a duração somente após a arte ter sido desenhada.
    await visible.future;
    splashTime.start();
  }
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    // Android lê o appId correspondente ao produto no google-services.json.
    await Firebase.initializeApp();
  } else {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }
  if (showsProductSplash) {
    final remaining = const Duration(seconds: 2) - splashTime.elapsed;
    if (remaining > Duration.zero) await Future<void>.delayed(remaining);
  }
  runApp(AppWidget(audience: audience));
}
