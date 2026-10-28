import 'driver_badge_printer_stub.dart'
    if (dart.library.js_interop) 'driver_badge_printer_web.dart';

abstract interface class DriverBadgePrinter {
  bool get supported;

  /// Abre o diálogo de impressão. Cancelar não significa falha nem impressão concluída.
  Future<void> printHtml(String html);
}

DriverBadgePrinter createDriverBadgePrinter() => createBadgePrinter();
