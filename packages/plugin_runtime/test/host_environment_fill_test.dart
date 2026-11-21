import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_runtime/plugin_runtime.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

/// 入力欄に書き込む (契約 v0.28 §2.17、rasq-client D-642)。
void main() {
  final relayed = <(String, Map<String, Object?>)>[];
  RasqHostEnvironment env(Set<String> perms) => RasqHostEnvironment(
        permissions: perms,
        webHosts: const {'x.com'},
        appFns: const {RasqHostFns.webOpen, RasqHostFns.webFill},
        onAppFn: (fn, args) => relayed.add((fn, args)),
      );
  Map<String, Object?> call(RasqHostEnvironment e, String fn, Map<String, Object?> args) => (jsonDecode(e.dispatch(jsonEncode({'callId': 'c', 'fn': fn, 'args': args}))) as Map).cast<String, Object?>();
  String? code(Map<String, Object?> r) => (r['error'] as Map?)?['code'] as String?;

  test('受け付けて requestId、上限と 1 秒に 1 回、権限', () {
    final e = env({RasqPermissions.webOpen, RasqPermissions.webFill});
    final surface = (call(e, 'web.open', {'token': 't', 'url': 'https://x.com/'})['value']! as Map)['surface'];
    relayed.clear();
    final r = call(e, 'web.fill', {'surface': surface, 'fields': [{'selector': 'textarea', 'value': '本文'}]});
    expect((r['value']! as Map)['requestId'], isA<String>());
    expect(relayed.single.$2['fields'], [{'selector': 'textarea', 'value': '本文'}]);
    expect(code(call(e, 'web.fill', {'surface': surface, 'fields': [{'selector': 'a', 'value': 'b'}]})), 'D01', reason: '1 秒に 1 回');
    expect(code(call(e, 'web.fill', {'surface': 'nope', 'fields': [{'selector': 'a', 'value': 'b'}]})), 'D01');
    final e2 = env({RasqPermissions.webOpen, RasqPermissions.webFill});
    final s2 = (call(e2, 'web.open', {'token': 't', 'url': 'https://x.com/'})['value']! as Map)['surface'];
    expect(code(call(e2, 'web.fill', {'surface': s2, 'fields': [for (var i = 0; i < 21; i++) {'selector': 'a', 'value': 'b'}]})), 'D01');
    expect(code(call(e2, 'web.fill', {'surface': s2, 'fields': [{'selector': 'a', 'value': 'x' * 20001}]})), 'D01');
    expect(code(call(e2, 'web.fill', {'surface': s2, 'fields': [{'selector': 'a' * 257, 'value': 'x'}]})), 'D01');
    expect(code(call(env({RasqPermissions.webOpen}), 'web.fill', {'surface': s2, 'fields': [{'selector': 'a', 'value': 'b'}]})), 'E01');
  });
}
