import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/backend/orgate_client.dart';
import 'package:rasq_client/backend/rasq_account_page_api.dart';
import 'package:rasq_client/features/profile/rasq_post_archive.dart';
import 'package:rasq_client/features/profile/rasq_post_tile.dart';
import 'package:rasq_client/features/users/follows_screen.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

/// 2026-12-16 の直し(D-936〜D-939)。
void main() {
  group('他のサーバーの人のフォロー / フォロワー (D-936)', () {
    UserSummary user(SnsKind kind, String instance, String handle) =>
        UserSummary(id: 'u', account: AccountId(kind: kind, instance: instance, handle: handle), displayName: 'x');

    test('別のサーバーの Mastodon / Misskey の人は、その人のサーバーのページへ', () {
      expect(remoteFollowsPage(user(SnsKind.mastodon, 'Other.example', 'alice@other.example'), viewerHost: 'mine.example', followers: true).toString(),
          'https://other.example/@alice/followers');
      expect(remoteFollowsPage(user(SnsKind.misskey, 'mk.example', 'bob'), viewerHost: 'mine.example', followers: false).toString(), 'https://mk.example/@bob/following');
    });

    test('同じサーバーの人・Bluesky・見ている側が分からないときは出さない', () {
      expect(remoteFollowsPage(user(SnsKind.mastodon, 'mine.example', 'alice'), viewerHost: 'MINE.example', followers: true), isNull);
      expect(remoteFollowsPage(user(SnsKind.bluesky, 'bsky.social', 'a.bsky.social'), viewerHost: 'mine.example', followers: true), isNull);
      expect(remoteFollowsPage(user(SnsKind.mastodon, 'other.example', 'alice'), viewerHost: null, followers: true), isNull);
    });
  });

  testWidgets('RASQ の投稿の作者のアイコンは長押しできる(プロフィールのプレビュー、D-937)', (tester) async {
    const post = RasqAccountPost(id: 'p1', body: '本文', author: RasqPostAuthor(id: 'a', handle: 'taro', displayName: 'タロ'));
    await tester.pumpWidget(ProviderScope(
      overrides: [sessionStorageProvider.overrideWithValue(MemorySessionStorage({})), pluginRegistryProvider.overrideWithValue(PluginRegistry())],
      child: MaterialApp(home: Scaffold(body: RasqPostTileView(post: post, onChanged: () {}))),
    ));
    await tester.pump();
    expect(tester.widget<RasqPostTile>(find.byType(RasqPostTile)).onAuthorLongPress, isNotNull);
  });

  group('過去の投稿の書き出し (D-939)', () {
    test('ページをたどって、posts.json・posts.html・画像を 1 つの zip に。本文はエスケープ', () async {
      final seen = <String>[];
      final mock = MockClient((req) async {
        seen.add(req.url.path + (req.url.queryParameters['until'] == null ? '' : '?until'));
        if (req.url.path.endsWith('/me/posts/export')) {
          final first = req.url.queryParameters['until'] == null;
          final posts = first
              ? [
                  {'id': 'p2', 'body': '<script>alert(1)</script>', 'createdAt': '2026-12-02T00:00:00Z', 'archived': true,
                    'images': [{'id': 'i1', 'url': 'https://central.test/post-images/i1', 'type': 'image'}]},
                ]
              : [
                  {'id': 'p1', 'body': 'はじめて', 'createdAt': '2026-12-01T00:00:00Z'},
                ];
          return http.Response(jsonEncode({'posts': posts, 'nextUntil': first ? '2026-12-02T00:00:00Z' : null}), 200, headers: {'content-type': 'application/json; charset=utf-8'});
        }
        return http.Response('nope', 404);
      });
      final api = RasqAccountPageApi(OrgateClient(baseUrl: Uri.parse('https://central.test'), httpClient: mock));
      final zip = await buildRasqPostsExport(api, imageBytes: (id) async => Uint8List.fromList([1, 2, 3]));
      final files = {for (final f in ZipDecoder().decodeBytes(zip)) f.name: f};
      expect(files.keys, containsAll(['posts.json', 'posts.html', 'images/i1.jpg']));
      final json = jsonDecode(utf8.decode(files['posts.json']!.content as List<int>)) as Map;
      expect([for (final p in json['posts'] as List) (p as Map)['id']], ['p2', 'p1']);
      final html = utf8.decode(files['posts.html']!.content as List<int>);
      expect(html, isNot(contains('<script>alert')));
      expect(html, contains('&lt;script&gt;'));
      expect(html, contains('src="images/i1.jpg"'));
      expect(seen.where((s) => s.contains('/me/posts/export')).length, 2);
    });
  });

  test('アーカイブのフラグは本人の応答の archived から', () {
    expect(RasqAccountPost.fromJson({'id': 'p', 'archived': true}).archived, isTrue);
    expect(RasqAccountPost.fromJson({'id': 'p'}).archived, isFalse);
  });
}
