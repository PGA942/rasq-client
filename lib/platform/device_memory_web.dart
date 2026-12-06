import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// `navigator.deviceMemory`(0.25〜8 などに丸めた GiB)。無いブラウザは null。
double? deviceMemoryGiB() {
  final nav = globalContext.getProperty<JSObject?>('navigator'.toJS);
  final v = nav?.getProperty<JSAny?>('deviceMemory'.toJS);
  return v.isA<JSNumber>() ? (v as JSNumber).toDartDouble : null;
}
