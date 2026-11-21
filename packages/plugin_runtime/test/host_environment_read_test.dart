import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_runtime/plugin_runtime.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

/// 文字を読む口 (契約 v0.27 §2.16、rasq-client D-640 / D-641): 受け付けて requestId を返し、アプリへ中継する。
void main() {
  final relayed = <(String, Map<String, Object?>)>[];
  RasqHostEnvironment env(Set<String> perms) => RasqHostEnvironment(
        permissions: perms,
        webHosts: const {'x.com'},
        appFns: const {RasqHostFns.webOpen, RasqHostFns.webRead, RasqHostFns.ocrRead},
        onAppFn: (fn, args) => relayed.add((fn, args)),
      );
  Map<String, Object?> call(RasqHostEnvironment e, String fn, Map<String, Object?> args) => (jsonDecode(e.dispatch(jsonEncode({'callId': 'c', 'fn': fn, 'args': args}))) as Map).cast<String, Object?>();
  String? code(Map<String, Object?> r) => (r['error'] as Map?)?['code'] as String?;
  Object? value(Map<String, Object?> r, String k) => (r['value'] as Map?)?[k];

  setUp(relayed.clear);

  test('ocr.read: 権限 ocr、画像の形と大きさ、受け付けたら requestId', () {
    final e = env({RasqPermissions.ocr});
    final r = call(e, 'ocr.read', {'media': {'bytesB64': 'QUJD', 'mimeType': 'image/png'}, 'langs': ['ja']});
    expect(value(r, 'requestId'), isA<String>());
    expect(relayed.single.$2, containsPair('requestId', value(r, 'requestId')));
    expect(code(call(e, 'ocr.read', {'media': {'bytesB64': 'QUJD', 'mimeType': 'text/plain'}})), 'D01');
    expect(code(call(e, 'ocr.read', {})), 'D01');
    expect(code(call(env(const {}), 'ocr.read', {'media': {'bytesB64': 'QUJD', 'mimeType': 'image/png'}})), 'E01');
  });

  test('web.read: web.read と web.open、自分の Web カラム、理由は 1〜160 字', () {
    final e = env({RasqPermissions.webOpen, RasqPermissions.webRead});
    final surface = value(call(e, 'web.open', {'token': 't', 'url': 'https://x.com/'}), 'surface');
    relayed.clear();
    final r = call(e, 'web.read', {'surface': surface, 'prompt': '投稿の文字数を数えます'});
    expect(value(r, 'requestId'), isA<String>());
    expect(relayed.single.$1, 'web.read');
    expect(code(call(e, 'web.read', {'surface': 'nope', 'prompt': 'p'})), 'D01');
    expect(code(call(e, 'web.read', {'surface': surface, 'prompt': ''})), 'D01');
    expect(code(call(e, 'web.read', {'surface': surface, 'prompt': 'あ' * 161})), 'D01');
    expect(code(call(env({RasqPermissions.webOpen}), 'web.read', {'surface': surface, 'prompt': 'p'})), 'E01');
  });
}
