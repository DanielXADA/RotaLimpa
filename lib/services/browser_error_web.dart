import 'dart:js_interop';
import 'dart:js_interop_unsafe';

String? browserErrorDetail(Object error) {
  try {
    final object = error as JSObject;
    final inner = object.getProperty<JSAny?>('error'.toJS);
    if (inner != null) {
      final value = inner.isA<JSBoxedDartObject>()
          ? (inner as JSBoxedDartObject).toDart
          : inner.dartify();
      if (value != null) return value.toString();
    }
    final code = object.getProperty<JSAny?>('code'.toJS)?.dartify();
    final message = object.getProperty<JSAny?>('message'.toJS)?.dartify();
    if (code is String || message is String) {
      return [
        if (code is String) code,
        if (message is String) message,
      ].join(': ');
    }
  } catch (_) {}
  return null;
}
