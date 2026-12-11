import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/backend/orgate_client.dart';
import 'package:rasq_client/backend/rasq_account.dart';
import 'package:rasq_client/backend/rasq_collections_api.dart';
import 'package:rasq_client/features/collections/rasq_collection_screen.dart';
import 'package:rasq_client/features/profile/profile_image_flow.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

/// RASQ リスト / RASQ クリップのプロフィールの見出し (D-900、Central S-155): バナー / アイコン / 名前と種類 / 作った人 / 説明 /
/// 数と日付 / フォロー。作った人は … のメニュー(1 段)からアイコン / バナーを変える・外す。
void main() {
  http.Response json(Object body, [int code = 200]) => http.Response.bytes(utf8.encode(jsonEncode(body)), code, headers: {'content-type': 'application/json'});

  test('モデル: iconUrl / bannerUrl / createdAt を読む(http(s) でない URL は捨てる)。無いサーバーでは null', () {
    final c = RasqCollection.fromJson({
      'id': 'rl1', 'kind': 'clip', 'name': 'まとめ', 'owner': {'id': 'a', 'handle': 'taro'},
      'iconUrl': 'https://central.test/api/v1/profile-images/i1', 'bannerUrl': 'javascript:alert(1)', 'createdAt': '2026-09-01T00:00:00Z',
    });
    expect(c.iconUrl.toString(), 'https://central.test/api/v1/profile-images/i1');
    expect(c.bannerUrl, isNull);
    expect(c.createdAt, DateTime.utc(2026, 9, 1));
    // 詳細で見ている人との関係を載せても、見出しの項目は残る。
    final v = c.withViewer(canFetch: true, following: true, isOwner: false);
    expect((v.iconUrl, v.createdAt), (c.iconUrl, c.createdAt));
    final old = RasqCollection.fromJson({'id': 'x', 'kind': 'list', 'name': 'n', 'owner': const <String, Object?>{}});
    expect((old.iconUrl, old.bannerUrl, old.createdAt), (null, null, null));
  });

  test('API: 画像は PUT /me/rasq-collections/{id}/icon|banner(画像のバイト列)、外すのは DELETE', () async {
    final hits = <String>[];
    final mock = MockClient((req) async {
      final path = req.url.path.replaceFirst('/api/v1', '');
      hits.add('${req.method} $path ${req.headers['content-type'] ?? ''}'.trim());
      final summary = {'id': 'rl1', 'kind': 'list', 'name': 'n', 'owner': {'id': 'a', 'handle': 'taro'}, if (req.method == 'PUT') 'iconUrl': 'https://central.test/api/v1/profile-images/new'};
      if (req.method == 'GET') return json({'collection': summary, 'items': <Object>[], 'viewer': {'isOwner': true}});
      if (req.method == 'DELETE') return json(summary);
      return json(summary);
    });
    final api = RasqCollectionsApi(OrgateClient(baseUrl: Uri.parse('https://central.test'), httpClient: mock));
    final up = await api.setImage('rl1', RasqCollectionImage.icon, (bytes: [1, 2, 3], contentType: 'image/png'));
    expect(up.iconUrl.toString(), 'https://central.test/api/v1/profile-images/new');
    await api.setImage('rl1', RasqCollectionImage.banner, null);
    expect(hits, [
      'PUT /me/rasq-collections/rl1/icon image/png',
      'DELETE /me/rasq-collections/rl1/banner',
      'GET /rasq-collections/rl1',
    ]);
  });

  Future<({List<String> calls, ProviderContainer c})> pump(WidgetTester tester, {required bool owner, bool withImages = true}) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final calls = <String>[];
    var icon = withImages ? 'https://central.test/api/v1/profile-images/icon1' : null;
    Map<String, Object?> detail() => {
          'collection': {
            'id': 'rl1', 'code': 'ListCode111111111111', 'kind': 'list', 'name': '絵描きさん', 'description': '#お絵描き の人たち', 'visibility': 'public',
            'owner': {'id': owner ? 'acc-1' : 'acc-2', 'handle': owner ? 'tester' : 'hanako', 'displayName': owner ? 'テスター' : 'ハナコ'},
            'itemCount': 2, 'followerCount': 5, 'instances': <Object>[], 'createdAt': '2026-09-01T00:00:00Z',
            'refreshedAt': DateTime.now().toUtc().toIso8601String(), 'url': 'https://central.test/@hanako/lists/ListCode111111111111',
            'iconUrl': ?icon,
            if (withImages) 'bannerUrl': 'https://central.test/api/v1/profile-images/banner1',
          },
          'items': <Object>[],
          'posts': <Object>[],
          'viewer': {'isOwner': owner, 'following': false, 'eligible': owner},
          'refresh': 'fresh',
        };
    final mock = MockClient((req) async {
      final path = req.url.path.replaceFirst('/api/v1', '');
      final route = '${req.method} $path';
      calls.add(route);
      switch (route) {
        case 'GET /me':
          return json({'id': 'acc-1', 'handle': 'tester', 'displayName': 'テスター'});
        case 'GET /rasq-collections/ListCode111111111111' || 'GET /rasq-collections/rl1':
          return json(detail());
        case 'PUT /me/rasq-collections/rl1/icon':
          icon = 'https://central.test/api/v1/profile-images/icon2';
          return json((detail()['collection'] as Map));
        case 'DELETE /me/rasq-collections/rl1/icon':
          icon = null;
          return json((detail()['collection'] as Map));
      }
      if (req.method != 'GET') return json(const <String, Object?>{});
      return json({'error': {'code': '404', 'message': 'not found'}}, 404);
    });
    final store = MemorySessionStorage({
      SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key}),
      OrgateAccountNotifier.storageKey: jsonEncode({'deviceId': 'device-abc', 'token': 'device-token', 'accountId': 'acc-1'}),
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(store),
        pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: (_) => const []))),
        orgateClientProvider.overrideWith((ref) => OrgateClient(baseUrl: Uri.parse('https://central.test'), httpClient: mock, tokenProvider: () => ref.read(orgateTokenHolderProvider).token)),
        centralBaseUrlProvider.overrideWithValue(Uri.parse('https://central.test')),
        orgateBaseUrlProvider.overrideWithValue(Uri.parse('https://central.test')),
        // 画像を選ぶ / 加工する画面は開かず、決まった画像を返す。
        profileImagePickerProvider.overrideWithValue(() async => (bytes: Uint8List.fromList([0x89, 0x50, 0x4e, 0x47]), name: 'icon.png', mime: 'image/png')),
        profileImageEditorProvider.overrideWithValue((_, img, _) async => img),
      ],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
    final c = ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
    c.read(routerProvider).push(Routes.rasqCollection('ListCode111111111111'));
    await tester.pumpAndSettle();
    expect(find.byType(RasqCollectionScreen), findsOneWidget);
    return (calls: calls, c: c);
  }

  Future<void> tearDownApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 16));
  }

  testWidgets('ほかの人のリスト: ユーザーのページと同じ見出し(バナー / アイコン / 名前 / 作った人 / 説明 / 数と作成日)とフォロー', (tester) async {
    await pump(tester, owner: false);
    expect(find.byType(RasqCollectionProfileHeader), findsOneWidget);
    expect(find.byKey(const ValueKey('rasqCollection.banner')), findsOneWidget);
    expect(find.byKey(const ValueKey('rasqCollection.icon')), findsOneWidget);
    expect(find.byKey(const ValueKey('rasqCollection.name')), findsOneWidget);
    expect(find.text('RASQ リスト'), findsOneWidget);
    expect(find.byKey(const ValueKey('rasqCollection.owner')), findsOneWidget);
    expect(find.text('@hanako'), findsOneWidget);
    expect(find.byKey(const ValueKey('rasqCollection.description')), findsOneWidget);
    final meta = find.byKey(const ValueKey('rasqCollection.meta'));
    expect(find.descendant(of: meta, matching: find.text('2人')), findsOneWidget);
    expect(find.descendant(of: meta, matching: find.text('フォロワー 5')), findsOneWidget);
    expect(find.descendant(of: meta, matching: find.textContaining('作成 2026')), findsOneWidget);
    expect(find.byKey(const ValueKey('rasqCollection.follow')), findsOneWidget);
    // タブはアカウントページと同じ部品(見出しごと畳める)。
    expect(find.text('投稿'), findsWidgets);
    expect(find.text('メンバー'), findsOneWidget);
    // ほかの人のものには、画像を変える口を出さない。
    await tester.tap(find.byTooltip('メニュー').last);
    await tester.pumpAndSettle();
    expect(find.text('アイコンを変更'), findsNothing);
    await tearDownApp(tester);
  });

  testWidgets('画像の無いリスト: アイコンは種類の絵、バナーは無地', (tester) async {
    await pump(tester, owner: false, withImages: false);
    expect(find.byKey(const ValueKey('rasqCollection.icon.empty')), findsOneWidget);
    expect(find.byKey(const ValueKey('rasqCollection.banner.empty')), findsOneWidget);
    await tearDownApp(tester);
  });

  testWidgets('自分のリスト: … のメニュー(1 段)からアイコンを変える → PUT、外す → DELETE。フォローのボタンは出さない', (tester) async {
    final r = await pump(tester, owner: true);
    expect(find.byKey(const ValueKey('rasqCollection.follow')), findsNothing);
    await tester.tap(find.byTooltip('メニュー').last);
    await tester.pumpAndSettle();
    expect(find.text('アイコンを変更'), findsOneWidget);
    expect(find.text('アイコンを外す'), findsOneWidget);
    expect(find.text('バナーを変更'), findsOneWidget);
    expect(find.text('バナーを外す'), findsOneWidget);
    await tester.tap(find.text('アイコンを変更'));
    await tester.pumpAndSettle();
    expect(r.calls, contains('PUT /me/rasq-collections/rl1/icon'));

    await tester.tap(find.byTooltip('メニュー').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('アイコンを外す'));
    await tester.pumpAndSettle();
    expect(r.calls, contains('DELETE /me/rasq-collections/rl1/icon'));
    expect(find.byKey(const ValueKey('rasqCollection.icon.empty')), findsOneWidget);
    await tearDownApp(tester);
  });
}
