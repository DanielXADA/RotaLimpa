import 'dart:convert';
import 'package:qr_flutter/qr_flutter.dart';
import '../models/driver_credentials.dart';
import '../models/saved_driver_access.dart';

/// Documento local de impressão. Não inclui UID, contato, URL com segredo ou recursos externos.
String buildDriverBadgeHtml({
  required String name,
  required SavedDriverAccess access,
}) {
  if (access.pending != null) {
    throw StateError(
      'Conclua a renovação pendente antes de imprimir o crachá.',
    );
  }
  if (!DriverCredentials.validId(access.id) ||
      !DriverCredentials.validPin(access.password)) {
    throw const FormatException('A credencial não está válida para impressão.');
  }
  if (name.length > 160) {
    throw const FormatException(
      'Confira o nome do motorista antes de imprimir.',
    );
  }
  final escape = const HtmlEscape(HtmlEscapeMode.element).convert;
  final qr = QrImage(
    QrCode.fromData(
      data: DriverCredentials.qrPayload(access.id, access.password),
      errorCorrectLevel: QrErrorCorrectLevel.M,
    ),
  );
  const quiet = 4;
  final size = qr.moduleCount + quiet * 2;
  final modules = StringBuffer();
  for (var row = 0; row < qr.moduleCount; row++) {
    for (var col = 0; col < qr.moduleCount; col++) {
      if (qr.isDark(row, col)) {
        modules.write(
          '<rect x="${col + quiet}" y="${row + quiet}" width="1" height="1"/>',
        );
      }
    }
  }
  return '''<!doctype html>
<html lang="pt-BR"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>Crachá GPSColetaRT</title>
<style>
@page { size: A4 portrait; margin: 12mm; }
* { box-sizing: border-box; }
body { margin: 0; color: #06234b; background: #fff; font-family: Arial, sans-serif; }
.guide { max-width: 600px; padding: 16px; margin-bottom: 12px; color: #42566c; font-size: 14px; line-height: 1.5; }
.badge { width: 70mm; min-height: 110mm; padding: 5mm; border: 1px dashed #94a3b8; border-radius: 3mm; break-inside: avoid; }
.brand { border-top: 3mm solid #06234b; padding-top: 3mm; font-size: 19pt; font-weight: 800; letter-spacing: -.5px; }
.product { color: #007a57; margin-top: 1mm; font-size: 8pt; font-weight: bold; letter-spacing: 1px; }
h1 { margin: 4mm 0 3mm; font-size: 14pt; line-height: 1.2; overflow-wrap: anywhere; }
.label { margin: 2mm 0 .7mm; font-size: 8pt; font-weight: bold; letter-spacing: .8px; }
.value { margin: 0; color: #06234b; font-family: 'Courier New', monospace; font-size: 12pt; font-weight: bold; letter-spacing: .2px; }
.qr { display: block; width: 43mm; height: 43mm; margin: 2mm auto 1mm; }
.instruction { text-align: center; font-size: 8pt; line-height: 1.35; margin: 0; }
.footer { border-top: 1px solid #cbd5e1; margin-top: 3mm; padding-top: 2mm; font-size: 7pt; line-height: 1.4; }
@media print { .guide { display: none; } body { padding: 0; } }
</style></head><body>
<p class="guide">Crachá de acesso do motorista. Na impressão, use papel A4 e escala 100%. Você pode escolher uma impressora ou Salvar como PDF. Recorte na borda pontilhada.</p>
<section class="badge" aria-label="Crachá de acesso do motorista">
<div class="brand">GPSColetaRT</div><div class="product">ROTA LIMPA · MOTORISTA</div>
<h1>${escape(name.trim().isEmpty ? 'Motorista' : name.trim())}</h1>
<p class="label">ID DE ACESSO</p><p class="value">${escape(access.id)}</p>
<p class="label">SENHA</p><p class="value">${escape(access.password)}</p>
<svg class="qr" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 $size $size" shape-rendering="crispEdges" role="img" aria-label="QR Code de acesso do motorista"><rect width="$size" height="$size" fill="white"/><g fill="black">$modules</g></svg>
<p class="instruction">No GPSColetaRT, escolha<br><strong>Escanear QR Code do crachá.</strong></p>
<p class="footer">Credencial · versão ${access.version}<br>Uso pessoal. Entregue somente ao motorista.<br>Em caso de perda, solicite a renovação do acesso.</p>
</section></body></html>''';
}
