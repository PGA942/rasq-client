import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_runtime/plugin_runtime.dart';

void main() {
  test('同梱の Misskey WASM は読む側の ID と元の URL の両方を返す', () {
    const origin = 'https://origin.example/notes/original123';
    final note = {
      'id': 'copy456',
      'uri': origin,
      'createdAt': '2026-11-26T00:00:00Z',
      'user': {'id': 'u', 'username': 'alice', 'host': 'origin.example'},
      'text': 'federated',
    };
    final env = RasqHostEnvironment(
      permissions: const {'network'},
      fetchHosts: const {'reader.example'},
      storage: <String, Object?>{},
      fetch: (request) => SyncFetchResponse(status: 200,
        headers: const {'content-type': 'application/json'},
        bodyText: jsonEncode(request.url.toString().endsWith('/api/notes/show') ? note : [])),
    );
    final runtime = WasmPluginController(
      wasmBytes: File('assets/plugins/misskey_wasm_sample.wasm').readAsBytesSync(), env: env,
    )..load();
    addTearDown(runtime.dispose);
    final result = runtime.invoke('sns.thread', {'host': 'reader.example', 'id': 'copy456'});
    expect(result['ok'], true, reason: result.toString());
    final post = (((result['value'] as Map)['thread'] as Map)['post'] as Map);
    expect(post['id'], 'copy456');
    expect(post['url'], origin);
  });
}
