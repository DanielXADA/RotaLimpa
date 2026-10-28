import 'driver_badge_printer.dart';

DriverBadgePrinter createBadgePrinter() => const _Unavailable();

class _Unavailable implements DriverBadgePrinter {
  const _Unavailable();
  @override
  bool get supported => false;
  @override
  Future<void> printHtml(String html) async =>
      throw UnsupportedError('Abra a plataforma web para imprimir o crachá.');
}
