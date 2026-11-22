import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_runtime/plugin_runtime.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

/// 固定投稿 (契約 v0.30、D-646): 同梱の SNS プラグイン(wasm を実物で)の `sns.user` が載せ、取れなければ「分からない」。
void main() {
  WasmSnsSession sessionOf(String asset, SnsKind kind, String host, SyncFetchResponse Function(SyncFetchRequest req) server) {
    final controller = WasmPluginController(
      wasmBytes: File('../../assets/plugins/$asset').readAsBytesSync(),
      env: RasqHostEnvironment(permissions: {RasqPermissions.network, RasqPermissions.storageSafe}, fetchHosts: {host}, fetch: server),
    );
    addTearDown(controller.dispose);
    controller.load();
    return WasmSnsSession(
      account: AccountId(kind: kind, instance: host, handle: 'me'),
      pluginId: 'p',
      extraArgs: {'host': host, 'token': 'tok'},
      invoke: (fn, args) async => controller.invoke(fn, args),
    );
  }

  SyncFetchResponse ok(Object body) => SyncFetchResponse(status: 200, bodyText: jsonEncode(body));

  test('Misskey', () async {
    final s = sessionOf('misskey_wasm_sample.wasm', SnsKind.misskey, 'misskey.example', (req) => ok({
          'id': 'u', 'username': 'u',
          'pinnedNotes': [{'id': 'p', 'createdAt': '2026-11-22T00:00:00.000Z', 'text': '無断転載禁止', 'user': {'id': 'u', 'username': 'u'}}],
        }));
    final p = await s.user('u');
    expect(p.pinnedPosts.single.body, '無断転載禁止');
    expect(p.pinnedPostsUnavailable, isFalse);
  });

  for (final down in [false, true]) {
    test('Mastodon${down ? '(取れない)' : ''}', () async {
      final s = sessionOf('mastodon_wasm.wasm', SnsKind.mastodon, 'mastodon.example', (req) {
        if (!req.url.toString().contains('/statuses')) return ok({'id': '9', 'acct': 'alice', 'username': 'alice'});
        if (down) return const SyncFetchResponse(status: 503, bodyText: '{}');
        return ok([{'id': '1', 'content': '<p>無断転載禁止</p>', 'created_at': '2026-11-22T00:00:00.000Z', 'account': {'id': '9', 'acct': 'alice', 'username': 'alice'}}]);
      });
      final p = await s.user('9');
      expect(p.pinnedPostsUnavailable, down);
      expect(p.pinnedPosts.map((e) => e.body.trim()), down ? isEmpty : ['無断転載禁止']);
    });
  }
}
