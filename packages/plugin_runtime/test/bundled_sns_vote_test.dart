import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_runtime/plugin_runtime.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

/// 投票 (契約 v0.29、D-645): 同梱の SNS プラグイン(assets/plugins の wasm を実物で)が `sns.vote` を送れること。
void main() {
  WasmSnsSession sessionOf(String asset, SnsKind kind, String host, SyncFetchResponse Function(SyncFetchRequest req, Map<String, Object?> body) server) {
    final env = RasqHostEnvironment(permissions: {RasqPermissions.network, RasqPermissions.storageSafe}, fetchHosts: {host}, fetch: (req) {
      final body = req.body == null || req.body!.isEmpty ? <String, Object?>{} : (jsonDecode(req.body!) as Map).cast<String, Object?>();
      return server(req, body);
    });
    final controller = WasmPluginController(wasmBytes: File('../../assets/plugins/$asset').readAsBytesSync(), env: env);
    addTearDown(controller.dispose);
    controller.load();
    return WasmSnsSession(
      account: AccountId(kind: kind, instance: host, handle: 'me'),
      pluginId: 'p',
      extraArgs: {'host': host, 'token': 'tok'},
      invoke: (fn, args) async => controller.invoke(fn, args),
    );
  }

  test('Misskey: TL に投票が載り、投票すると票が入る', () async {
    final voted = <int>{};
    final s = sessionOf('misskey_wasm_sample.wasm', SnsKind.misskey, 'misskey.example', (req, body) {
      if (req.url.toString().endsWith('/notes/polls/vote')) {
        voted.add(body['choice']! as int);
        return const SyncFetchResponse(status: 204, bodyText: '');
      }
      final note = {
        'id': 'n1', 'createdAt': '2026-11-22T00:00:00.000Z', 'text': 'q', 'user': {'id': 'u', 'username': 'u'},
        'poll': {
          'multiple': false,
          'expiresAt': '2026-11-30T00:00:00.000Z',
          'choices': [for (var i = 0; i < 2; i++) {'text': 'c$i', 'votes': voted.contains(i) ? 1 : 0, 'isVoted': voted.contains(i)}],
        },
      };
      return SyncFetchResponse(status: 200, bodyText: jsonEncode(req.url.toString().endsWith('/notes/show') ? note : [note]));
    });
    final before = (await s.timeline(TimelineKind.home)).items.single.poll!;
    expect((before.voted, before.options.length, before.expiresAt), (false, 2, DateTime.utc(2026, 11, 30)));
    final after = await s.vote('n1', {1});
    expect(after.votedIndices, {1});
    expect(after.options[1].votes, 1);
  });

  test('Mastodon: 投稿から投票の id を引いて送る', () async {
    final sent = <Object?>[];
    final s = sessionOf('mastodon_wasm.wasm', SnsKind.mastodon, 'mastodon.example', (req, body) {
      if (req.method == 'POST') {
        sent.add([req.url.toString(), body['choices']]);
        return SyncFetchResponse(status: 200, bodyText: jsonEncode({'id': 'p9', 'multiple': false, 'expires_at': null, 'voted': true, 'own_votes': [0], 'options': [{'title': 'a', 'votes_count': 4}]}));
      }
      return SyncFetchResponse(status: 200, bodyText: jsonEncode({'id': 's1', 'poll': {'id': 'p9'}}));
    });
    final after = await s.vote('s1', {0});
    expect(sent.single, ['https://mastodon.example/api/v1/polls/p9/votes', [0]]);
    expect(after.votedIndices, {0});
    expect(after.options.single.votes, 4);
  });

  test('投票の口の無いプラグイン(C01)は UnsupportedError', () async {
    final s = WasmSnsSession(
      account: const AccountId(kind: SnsKind.bluesky, instance: 'bsky.social', handle: 'me'),
      invoke: (fn, args) async => {'ok': false, 'error': {'code': 'C01', 'message': 'unsupported fn: $fn'}},
    );
    await expectLater(s.vote('x', {0}), throwsUnsupportedError);
  });
}
