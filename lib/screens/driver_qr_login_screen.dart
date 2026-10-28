import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../models/driver_credentials.dart';

class DriverQrLoginScreen extends StatefulWidget {
  const DriverQrLoginScreen({super.key});

  @override
  State<DriverQrLoginScreen> createState() => _DriverQrLoginScreenState();
}

class _DriverQrLoginScreenState extends State<DriverQrLoginScreen> {
  final controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
  );
  bool handled = false;
  String? message;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void detect(BarcodeCapture capture) {
    if (handled || capture.barcodes.isEmpty) return;
    final value = capture.barcodes.first.rawValue;
    if (value == null ||
        DriverCredentials.credentialFromQrPayload(value) == null) {
      setState(() => message = 'Aponte para o QR Code do crachá Rota Limpa.');
      return;
    }
    handled = true;
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Entrar com QR Code')),
    body: Stack(
      fit: StackFit.expand,
      children: [
        MobileScanner(controller: controller, onDetect: detect),
        SafeArea(
          child: Column(
            children: [
              const Spacer(),
              Container(
                margin: const EdgeInsets.all(20),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.black87,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  message ?? 'Posicione o QR Code do crachá dentro da câmera.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
