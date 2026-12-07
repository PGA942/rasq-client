import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// `navigator.deviceMemory`(0.25〜8 などに丸めた GiB)。無いブラウザは null。
double? deviceMemoryGiB() {
  final nav = globalContext.getProperty<JSObject?>('navigator'.toJS);
  final v = nav?.getProperty<JSAny?>('deviceMemory'.toJS);
  return v.isA<JSNumber>() ? (v as JSNumber).toDartDouble : null;
}

/// iPhone / iPad の WebKit(Safari・ホーム画面に置いた Web 版・iOS のほかのブラウザ)か (D-859)。
/// iPad の Safari は既定で Mac のふりをする(`MacIntel`)ので、タッチの点の数で見分ける。
bool appleTouchWebKit() {
  final nav = globalContext.getProperty<JSObject?>('navigator'.toJS);
  if (nav == null) return false;
  String str(String k) {
    final v = nav.getProperty<JSAny?>(k.toJS);
    return v.isA<JSString>() ? (v as JSString).toDart : '';
  }

  final touch = nav.getProperty<JSAny?>('maxTouchPoints'.toJS);
  final points = touch.isA<JSNumber>() ? (touch as JSNumber).toDartInt : 0;
  final ua = str('userAgent');
  return RegExp('iPhone|iPad|iPod').hasMatch(ua) || (str('platform') == 'MacIntel' && points > 1);
}
