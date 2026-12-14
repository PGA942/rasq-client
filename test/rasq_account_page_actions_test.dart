import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/backend/orgate_client.dart';
import 'package:rasq_client/backend/rasq_account.dart';
import 'package:rasq_client/features/profile/rasq_account_page_screen.dart';
import 'package:rasq_client/mock/mock_data.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

/// RASQ アカウントページの操作 (D-896 / D-897 / D-899): ほかの人のページのフォロー / 解除、… のメニューが 1 段(入れ子にしない)、
/// 再読み込みのボタン。サーバーは MockClient で Central の口をまねる。
void main() {
  http.Response json(Object body, [int code = 200]) => http.Response.bytes(utf8.encode(jsonEncode(body)), code, headers: {'content-type': 'application/json'});

  Future<({List<String> calls, Set<String> following})> pump(WidgetTester tester, {required String handle}) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final calls = <String>[];
    final following = <String>{};
    final mock = MockClient((req) async {
      final path = req.url.path.replaceFirst('/api/v1', '');
      calls.add('${req.method} $path');
      switch ('${req.method} $path') {
        case 'GET /me':
          return json({'id': 'acc-1', 'handle': 'taro', 'displayName': 'タロ'});
        case 'GET /accounts/taro':
          return json({'id': 'acc-1', 'handle': 'taro', 'displayName': 'タロ'});
        case 'GET /accounts/hanako':
          return json({
            'id': 'acc-2', 'handle': 'hanako', 'displayName': 'ハナコ',
            'followingCount': 4, 'followerCount': following.contains('acc-2') ? 8 : 7,
            'snsAccounts': [
              {'accountKey': 'misskey:mk.example:hanako', 'kind': 'misskey', 'instance': 'mk.example', 'handle': 'hanako', 'displayName': 'ハナコ', 'serverName': 'Mk', 'visible': true},
              {'accountKey': 'mastodon:mstdn.example:hanako', 'kind': 'mastodon', 'instance': 'mstdn.example', 'handle': 'hanako', 'displayName': 'ハナコ', 'serverName': 'Mstdn', 'visible': true},
            ],
          });
        case 'GET /accounts/taro/posts' || 'GET /accounts/hanako/posts':
          return json({'source': 'rasq', 'limit': 3, 'posts': <Object>[]});
        case 'GET /me/following':
          return json([for (final id in following) {'id': id, 'handle': 'hanako', 'displayName': 'ハナコ', 'createdAt': '2026-12-11T00:00:00Z'}]);
        case 'PUT /me/following/acc-2':
          following.add('acc-2');
          return http.Response('', 204);
        case 'DELETE /me/following/acc-2':
          following.remove('acc-2');
          return http.Response('', 204);
      }
      // 公開のフォロー中 / フォロワー (D-929、S-159)。
      if ('${req.method} $path' == 'GET /accounts/hanako/followers') {
        return json([{'id': 'acc-1', 'handle': 'taro', 'displayName': 'タロ', 'createdAt': '2026-12-12T00:00:00Z'}]);
      }
      if ('${req.method} $path' == 'GET /accounts/hanako/following') return json(<Object>[]);
      if (path.endsWith('/rasq-collections')) return json(<Object>[]);
      return json({'error': {'code': '404', 'message': 'not found'}}, 404);
    });
    final storage = MemorySessionStorage({
      SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key}),
      OrgateAccountNotifier.storageKey: jsonEncode({'deviceId': 'device-abc', 'token': 'device-token', 'accountId': 'acc-1'}),
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(storage),
        pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: MockData.timeline))),
        orgateClientProvider.overrideWith((ref) => OrgateClient(baseUrl: Uri.parse('https://central.test'), httpClient: mock, tokenProvider: () => ref.read(orgateTokenHolderProvider).token)),
        centralBaseUrlProvider.overrideWithValue(Uri.parse('https://central.test')),
        orgateBaseUrlProvider.overrideWithValue(Uri.parse('https://central.test')),
      ],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
    final c = ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
    c.read(routerProvider).push(Routes.rasqAccount(handle));
    await tester.pumpAndSettle();
    expect(find.byType(RasqAccountPageScreen), findsOneWidget);
    return (calls: calls, following: following);
  }

  Future<void> tearDownApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 16));
  }

  testWidgets('ほかの人のページ: フォローのボタン → PUT /me/following/{id} で「フォロー中」、もう一度で DELETE', (tester) async {
    final r = await pump(tester, handle: 'hanako');
    final button = find.byKey(const ValueKey('rasqPage.follow'));
    expect(button, findsOneWidget);
    expect(find.descendant(of: button, matching: find.text('フォロー')), findsOneWidget);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(r.calls, contains('PUT /me/following/acc-2'));
    expect(r.following, {'acc-2'});
    expect(find.descendant(of: button, matching: find.text('フォロー中')), findsOneWidget);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(r.calls, contains('DELETE /me/following/acc-2'));
    expect(r.following, isEmpty);
    expect(find.descendant(of: button, matching: find.text('フォロー')), findsOneWidget);
    await tearDownApp(tester);
  });

  testWidgets('自分のページにはフォローのボタンを出さない', (tester) async {
    await pump(tester, handle: 'taro');
    expect(find.byKey(const ValueKey('rasqPage.name')), findsOneWidget);
    expect(find.byKey(const ValueKey('rasqPage.follow')), findsNothing);
    await tearDownApp(tester);
  });

  testWidgets('… のメニューは 1 段: リンクの送り方とサーバーごとのサーバー情報が並び、「リンクを送る」の入れ子は無い', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await pump(tester, handle: 'hanako');
    await tester.tap(find.byKey(const ValueKey('rasqPage.more')));
    await tester.pumpAndSettle();
    expect(find.text('リンクを送る'), findsNothing);
    expect(find.text('リンクをコピー'), findsOneWidget);
    expect(find.text('投稿に貼る'), findsOneWidget);
    expect(find.text('Webブラウザで開く'), findsOneWidget);
    expect(find.text('他のアプリで共有'), findsOneWidget);
    expect(find.text('サーバー情報(mk.example)'), findsOneWidget);
    expect(find.text('サーバー情報(mstdn.example)'), findsOneWidget);
    // コピーは 1 回で済む(2 段目のドロップダウンを開かない)。
    await tester.tap(find.text('リンクをコピー'));
    await tester.pumpAndSettle();
    expect(copied, contains('hanako'));
    expect(find.text('リンクをコピーしました'), findsOneWidget);
    await tearDownApp(tester);
  });

  testWidgets('再読み込み (D-902): ヘッダーのボタンは無く、投稿のタブの上の「新しい投稿を読み込む」/ 上まで引っ張るで取り直す', (tester) async {
    final r = await pump(tester, handle: 'hanako');
    int count(String call) => r.calls.where((c) => c == call).length;
    expect(find.byKey(const ValueKey('rasqPage.reload')), findsNothing);
    final profiles = count('GET /accounts/hanako');
    final posts = count('GET /accounts/hanako/posts');
    await tester.tap(find.byKey(const ValueKey('rasqPage.reloadTile.posts')));
    await tester.pumpAndSettle();
    expect(count('GET /accounts/hanako'), profiles + 1);
    expect(count('GET /accounts/hanako/posts'), posts + 1);
    // ヘッダーより上まで引っ張る。
    await tester.fling(find.byKey(const ValueKey('rasqPage.posts.posts')), const Offset(0, 500), 1500);
    await tester.pumpAndSettle();
    expect(count('GET /accounts/hanako'), profiles + 2);
    await tearDownApp(tester);
  });

  testWidgets('フォロー / フォロワーの数 (D-902): 出ていて、フォローすると取り直してフォロワーが増える', (tester) async {
    await pump(tester, handle: 'hanako');
    final counts = find.byKey(const ValueKey('rasqPage.counts'));
    expect(find.descendant(of: counts, matching: find.text('4')), findsOneWidget);
    expect(find.descendant(of: counts, matching: find.text('7')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('rasqPage.follow')));
    await tester.pumpAndSettle();
    expect(find.descendant(of: counts, matching: find.text('8')), findsOneWidget);
    await tearDownApp(tester);
  });

  testWidgets('自分のページ (D-902): 「編集」はフォローの位置、ヘッダーは … だけ、右下は「+」(ブロードする)', (tester) async {
    await pump(tester, handle: 'taro');
    expect(find.descendant(of: find.byType(AppBar), matching: find.byKey(const ValueKey('rasqPage.edit'))), findsNothing);
    expect(find.byKey(const ValueKey('rasqPage.edit')), findsOneWidget);
    expect(find.byKey(const ValueKey('rasqPage.follow')), findsNothing);
    final fab = find.byKey(const ValueKey('rasqPage.compose'));
    expect(find.descendant(of: fab, matching: find.byIcon(Icons.add)), findsOneWidget);
    expect(find.byTooltip('ブロードする'), findsOneWidget);
    await tearDownApp(tester);
  });

  testWidgets('最初に開くタブ (D-902) と出さないタブ (D-930): 右端の設定の FOW で選んで決定すると、次に開いたときそのタブ', (tester) async {
    await pump(tester, handle: 'hanako');
    await tester.tap(find.byKey(const ValueKey('userPage.defaultTab.rasq')));
    await tester.pumpAndSettle();
    // 最初に開く = リスト、出さない = ページ。
    final list = find.descendant(of: find.byKey(const ValueKey('userPage.tabs.list')), matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(find.byKey(const ValueKey('userPage.tabs.first.lists')), 60, scrollable: list);
    // 板の下端に掛からないところまで。
    await tester.drag(list, const Offset(0, -120));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('userPage.tabs.first.lists')));
    await tester.scrollUntilVisible(find.byKey(const ValueKey('userPage.tabs.show.pages')), -60, scrollable: list);
    await tester.tap(find.byKey(const ValueKey('userPage.tabs.show.pages')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('決定').last);
    await tester.pumpAndSettle();
    final c = ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
    c.read(routerProvider).pop();
    await tester.pumpAndSettle();
    c.read(routerProvider).push(Routes.rasqAccount('hanako'));
    await tester.pumpAndSettle();
    final tabs = DefaultTabController.of(tester.element(find.byKey(const ValueKey('userPage.defaultTab.rasq'))));
    expect(tabs.index, 4, reason: '投稿・返信・引用・メディア・(ページは出さない)・リスト(0 から数えて 4)');
    expect(tabs.length, 8, reason: '9 つのうちページを出さない');
    await tearDownApp(tester);
  });

  testWidgets('出さないタブ (D-930): キャンセルなら元のまま', (tester) async {
    await pump(tester, handle: 'hanako');
    final before = DefaultTabController.of(tester.element(find.byKey(const ValueKey('userPage.defaultTab.rasq')))).length;
    await tester.tap(find.byKey(const ValueKey('userPage.defaultTab.rasq')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('userPage.tabs.show.pages')));
    await tester.pumpAndSettle();
    // いちばん下の行まで届く(板の外に隠れない)。
    final list = find.descendant(of: find.byKey(const ValueKey('userPage.tabs.list')), matching: find.byType(Scrollable)).first;
    await tester.fling(list, const Offset(0, -2000), 3000);
    await tester.pumpAndSettle();
    final last = tester.getRect(find.byKey(const ValueKey('userPage.tabs.show.reviews')));
    expect(last.bottom, lessThanOrEqualTo(tester.view.physicalSize.height / tester.view.devicePixelRatio));
    await tester.tap(find.text('キャンセル').last);
    await tester.pumpAndSettle();
    expect(DefaultTabController.of(tester.element(find.byKey(const ValueKey('userPage.defaultTab.rasq')))).length, before);
    await tearDownApp(tester);
  });

  testWidgets('フォロワーの数を押すと一覧 (D-929): 行を押すとその人の RASQ アカウントのページ', (tester) async {
    final r = await pump(tester, handle: 'hanako');
    await tester.tap(find.byKey(const ValueKey('rasqPage.count.followers')));
    await tester.pumpAndSettle();
    final c = ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
    expect(find.byKey(const ValueKey('rasqFollows')), findsOneWidget);
    expect(r.calls, contains('GET /accounts/hanako/followers'));
    expect(find.byKey(const ValueKey('rasqFollows.row.taro')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('rasqFollows.row.taro')));
    await tester.pumpAndSettle();
    expect(find.byType(RasqAccountPageScreen), findsWidgets);
    expect(r.calls, contains('GET /accounts/taro'));
    await tearDownApp(tester);
  });
}
