import 'dart:js_interop';
import 'driver_badge_printer.dart';

@JS('rotaLimpaPrintDriverBadge')
external JSPromise<JSBoolean> _print(JSString html);
DriverBadgePrinter createBadgePrinter() => const _WebPrinter();

class _WebPrinter implements DriverBadgePrinter {
  const _WebPrinter();
  @override
  bool get supported => true;
  @override
  Future<void> printHtml(String html) async {
    await _print(html.toJS).toDart;
  }
}
