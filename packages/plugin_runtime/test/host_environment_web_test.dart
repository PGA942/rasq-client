import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_runtime/plugin_runtime.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

/// Web カラムの口 (契約 v0.27 §2.15、rasq-client D-634)。
void main() {
  final relayed = <(String, Map<String, Object?>)>[];
  RasqHostEnvironment env({Set<String> perms = const {RasqPermissions.webOpen}, Set<String> hosts = const {'x.com'}}) => RasqHostEnvironment(
        permissions: perms,
        webHosts: hosts,
        appFns: const {RasqHostFns.webOpen, RasqHostFns.webNavigate, RasqHostFns.webClose},
        onAppFn: (fn, args) => relayed.add((fn, args)),
      );
  Map<String, dynamic> call(RasqHostEnvironment e, String fn, Map<String, Object?> args) => jsonDecode(e.dispatch(jsonEncode({'callId': 'c', 'fn': fn, 'args': args}))) as Map<String, dynamic>;

  setUp(relayed.clear);

  test('web.open は宣言のドメインの https だけ、surface を返して中継する', () {
    final e = env();
    final r = call(e, 'web.open', {'token': 't', 'url': 'https://x.com/intent/post?text=a'});
    expect(r['ok'], isTrue);
    final surface = r['value']['surface'];
    expect(relayed.single.$2['surface'], surface);
    expect(call(e, 'web.open', {'token': 't', 'url': 'http://x.com/'})['error']['code'], 'E01');
    expect(call(e, 'web.open', {'token': 't', 'url': 'https://evil.test/'})['error']['code'], 'E01');
    expect(call(e, 'web.open', {'url': 'https://x.com/'})['error']['code'], 'D01');
    expect(call(e, 'web.navigate', {'surface': 'nope', 'url': 'https://x.com/'})['error']['code'], 'D01');
    expect(call(e, 'web.navigate', {'surface': surface, 'url': 'https://x.com/b'})['ok'], isTrue);
    expect(call(e, 'web.close', {'surface': surface})['ok'], isTrue);
    expect(call(e, 'web.navigate', {'surface': surface, 'url': 'https://x.com/'})['error']['code'], 'D01');
  });

  test('権限が無い / * の宣言 / 読む口はまだ E01', () {
    expect(call(env(perms: const {}), 'web.open', {'token': 't', 'url': 'https://x.com/'})['error']['code'], 'E01');
    expect(call(env(hosts: const {'*'}), 'web.open', {'token': 't', 'url': 'https://x.com/'})['error']['code'], 'E01');
    expect(call(env(), 'web.read', {'surface': 's', 'prompt': 'p'})['error']['code'], 'E01');
    expect(webUrlPermitted('https://a.x.com/', {'*.x.com'}), isNotNull);
    expect(webUrlPermitted('https://u:p@x.com/', {'x.com'}), isNull);
  });
}
