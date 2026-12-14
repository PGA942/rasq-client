import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/rasq_open_link.dart';
import 'package:rasq_client/backend/orgate_client.dart';
import 'package:rasq_client/backend/rasq_account.dart';
import 'package:rasq_client/backend/rasq_account_page_api.dart';
import 'package:rasq_client/features/plugins/slot_plugins.dart' show isReviewedSlotSource;
import 'package:rasq_client/features/profile/rasq_post_tile.dart';
import 'package:rasq_client/features/store/store_providers.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

/// D-932: Que(キュー)は押すと ❤️(前は予測した絵 / ピッカー)。D-933: 共有のリンクは Web クライアント。D-934: ストアのインストール元。
void main() {
  testWidgets('Que を押すと ❤️(いいね)を付ける', (tester) async {
    final bodies = <Object?>[];
    final mock = MockClient((req) async {
      final path = req.url.path.replaceFirst('/api/v1', '');
      if (req.method == 'PUT' && path == '/posts/p1/queue') {
        bodies.add(jsonDecode(req.body));
        return http.Response.bytes(utf8.encode(jsonEncode({'id': 'p1', 'body': '本文', 'author': {'id': 'a', 'handle': 'taro', 'displayName': 'タロ'}, 'queues': [{'packId': null, 'stickerId': 'like', 'like': true, 'count': 1, 'mine': true}]})), 200, headers: {'content-type': 'application/json'});
      }
      return http.Response('{}', 404, headers: {'content-type': 'application/json'});
    });
    const post = RasqAccountPost(id: 'p1', body: '本文', author: RasqPostAuthor(id: 'a', handle: 'taro', displayName: 'タロ'));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(MemorySessionStorage({
          OrgateAccountNotifier.storageKey: jsonEncode({'deviceId': 'device-abc', 'token': 'device-token', 'accountId': 'acc-1'}),
        })),
        pluginRegistryProvider.overrideWithValue(PluginRegistry()),
        orgateAccountProvider.overrideWith(_SignedIn.new),
        orgateClientProvider.overrideWith((ref) => OrgateClient(baseUrl: Uri.parse('https://central.test'), httpClient: mock, tokenProvider: () => 'device-token')),
        centralBaseUrlProvider.overrideWithValue(Uri.parse('https://central.test')),
        orgateBaseUrlProvider.overrideWithValue(Uri.parse('https://central.test')),
      ],
      child: MaterialApp(home: Scaffold(body: RasqPostTileView(post: post, onChanged: () {}))),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('キュー'));
    await tester.pumpAndSettle();
    expect(bodies, [
      {'like': true},
    ]);
    expect(find.byKey(const ValueKey('emojiPicker')), findsNothing, reason: 'ピッカーは長押しだけ');
  });

  test('共有のリンク (D-933): RASQ の投稿は Lite の /p/<id>、SNS の投稿は /open#…', () {
    final central = Uri.parse('https://api.rasq.io');
    expect(rasqPostWebLink(central, 'abc', site: '').toString(), 'https://rasq.io/p/abc');
    expect(rasqPostWebLink(central, 'abc', site: 'https://lite.example').toString(), 'https://lite.example/p/abc');
    expect(rasqPostWebLink(Uri.parse('http://localhost:8080'), 'abc', site: '').toString(), 'http://localhost:8080/p/abc');
    final sns = Post(id: 'n1', account: const AccountId(kind: SnsKind.misskey, instance: 'mk.example', handle: 'me'), author: const UserSummary(id: 'u', account: AccountId(kind: SnsKind.misskey, instance: 'mk.example', handle: 'bob'), displayName: 'ボブ'), createdAt: DateTime(2026), body: 'x');
    expect(postShareLink(sns, central: central, rasq: false, webApp: 'https://apps.rasq.io', site: '').toString(), 'https://apps.rasq.io/open#p/misskey/mk.example/n1');
    expect(postShareLink(sns, central: null, rasq: false).toString(), 'https://mk.example/notes/n1');
  });

  test('インストール元 (D-934): URL の正規化と、公式でないストアから入れたものは審査なし', () {
    expect(storeSourceOrigin('https://store.example.com/api/v1/')?.toString(), 'https://store.example.com');
    expect(storeSourceOrigin('https://store.example.com/rasq/')?.toString(), 'https://store.example.com/rasq');
    expect(storeSourceOrigin('ftp://x'), isNull);
    expect(storeSourceOrigin('ねこ'), isNull);
    expect(isReviewedSlotSource('store:dev.a@1.0.0'), isTrue);
    unreviewedStorePluginIds.add('dev.a');
    addTearDown(unreviewedStorePluginIds.clear);
    expect(isReviewedSlotSource('store:dev.a@1.0.0'), isFalse);
    expect(isReviewedSlotSource('store:dev.b@1.0.0'), isTrue);
  });
}

class _SignedIn extends OrgateAccountNotifier {
  @override
  Future<RasqAccount?> build() async => RasqAccount.fromJson(const {'id': 'acc-1', 'handle': 'neko', 'displayName': 'ねこ'});
}
