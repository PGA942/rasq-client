import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Web 版 (D-593): Central の `/app/oauth-return.html` が、同じオリジンの RASQ のタブへ `state=…&receipt=…` を送ってくる。
void listenOAuthReturnChannel(void Function(String encoded) onReturn) {
  final channel = web.BroadcastChannel('rasq-oauth');
  channel.onmessage = ((web.MessageEvent e) {
    final data = e.data;
    if (data != null && data.isA<JSString>()) onReturn((data as JSString).toDart);
  }).toJS;
}
