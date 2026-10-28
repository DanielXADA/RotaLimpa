import 'package:flutter/material.dart';

/// Preserva a arte completa em diferentes proporções de tela.
class CitizenSplash extends StatefulWidget {
  const CitizenSplash({
    super.key,
    this.onVisible,
    this.assetPath = 'assets/images/splash_cidadao.png',
    this.semanticLabel = 'Rota Limpa',
  });
  final VoidCallback? onVisible;
  final String assetPath;
  final String semanticLabel;
  @override
  State<CitizenSplash> createState() => _CitizenSplashState();
}

class _CitizenSplashState extends State<CitizenSplash> {
  bool reported = false;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF031C40),
    body: SizedBox.expand(
      child: Image(
        image: AssetImage(widget.assetPath),
        fit: BoxFit.contain,
        semanticLabel: widget.semanticLabel,
        frameBuilder: (context, child, frame, synchronous) {
          if (!reported && (frame != null || synchronous)) {
            reported = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) widget.onVisible?.call();
            });
          }
          return child;
        },
      ),
    ),
  );
}
