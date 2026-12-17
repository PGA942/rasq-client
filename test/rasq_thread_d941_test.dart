import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/navigation.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/backend/orgate_client.dart';
import 'package:rasq_client/backend/rasq_account.dart';
import 'package:rasq_client/features/home/action_bar_config.dart';
import 'package:rasq_client/features/home/home_screen.dart';
import 'package:rasq_client/features/home/plugin_actions.dart';
import 'package:rasq_client/features/profile/rasq_account_row.dart';
import 'package:rasq_client/features/profile/rasq_post_screen.dart';
import 'package:rasq_client/mock/mock_data.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_client/shell/headers.dart';
import 'package:rasq_client/shell/third_column.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

/// D-941: RASQ のスレッドのページの 2 カラム・人の行・返信の添付・右上のアクションバー。
void main() {
  http.Response json(Object body, [int code = 200]) => http.Response.bytes(utf8.encode(jsonEncode(body)), code, headers: {'content-type': 'application/json'});
  const hanako = {'id': 'acc-2', 'handle': 'hanako', 'displayName': 'ハナコ'};

  Future<(ProviderContainer, List<String>)> pump(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final calls = <String>[];
    final mock = MockClient((req) async {
      final path = req.url.path.replaceFirst('/api/v1', '');
      calls.add('${req.method} $path');
      if (req.method == 'GET' && path == '/me') return json({'id': 'acc-1', 'handle': 'taro', 'displayName': 'タロ'});
      if (req.method == 'GET' && path == '/me/following') return json([]);
      if (req.method == 'PUT' && path == '/me/following/acc-2') return json({});
      if (req.method == 'GET' && path == '/posts/p1') {
        return json({'post': {'id': 'p1', 'author': hanako, 'body': 'もとの投稿', 'createdAt': '2026-09-20T00:00:00Z'}, 'replies': []});
      }
      if (req.method == 'GET' && path == '/posts/p1/reactions') {
        return json({'queues': [], 'rebroads': [{'account': hanako, 'at': '2026-09-20T02:00:00Z'}], 'quotes': []});
      }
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
    return (ProviderScope.containerOf(tester.element(find.byType(RasqApp))), calls);
  }

  testWidgets('幅の広い画面では、RASQ のスレッドも SNS の投稿と同じく第3カラムに開く(全画面にしない)', (tester) async {
    await pump(tester, const Size(2400, 1600));
    tester.element(find.byType(HomeScreen)).pushRasqPost('p1');
    await tester.pumpAndSettle();
    expect(find.byType(RasqPostScreen), findsOneWidget);
    expect(find.ancestor(of: find.byType(RasqPostScreen), matching: find.byType(PaneScope)), findsOneWidget, reason: '第3カラムの中');
    expect(find.byType(HomeScreen), findsOneWidget, reason: 'TL は第2カラムに残る');
  });

  testWidgets('狭い画面では、これまでどおり全画面のページ', (tester) async {
    await pump(tester, const Size(1080, 2340));
    tester.element(find.byType(HomeScreen)).pushRasqPost('p1');
    await tester.pumpAndSettle();
    expect(find.byType(RasqPostScreen), findsOneWidget);
    expect(find.ancestor(of: find.byType(RasqPostScreen), matching: find.byType(PaneScope)), findsNothing);
  });

  testWidgets('リブロードした人の行は SNS の人の行と同じ並び(フォローのピル)。押すとフォローする', (tester) async {
    final (c, calls) = await pump(tester, const Size(1080, 2340));
    c.read(routerProvider).push(Routes.rasqPostReactions('p1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('リブロード').last);
    await tester.pumpAndSettle();
    expect(find.byType(RasqAccountRow), findsOneWidget);
    final pill = find.byKey(const ValueKey('rasqAccountRow.follow.hanako'));
    expect(pill, findsOneWidget);
    expect(tester.widget<RasqTogglePillButton>(pill).active, isFalse);
    await tester.tap(pill);
    await tester.pumpAndSettle();
    expect(calls, contains('PUT /me/following/acc-2'));
  });

  testWidgets('右上のアクションバー: 並べたボタンがスレッドのページのヘッダーに出る(開いた投稿のタイルには出さない)。既定は空', (tester) async {
    final (c, _) = await pump(tester, const Size(1080, 2340));
    c.read(routerProvider).push(Routes.rasqPost('p1'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('rasqPost.p1.extraBar')), findsNothing, reason: '既定は空');
    c.read(actionBarConfigProvider(rasqExtraConfigKey).notifier).set(const ActionBarConfig(order: [rasqReplyActionId]));
    await tester.pumpAndSettle();
    final bar = find.byKey(const ValueKey('rasqPost.p1.extraBar'));
    expect(bar, findsOneWidget, reason: 'ヘッダーにだけ 1 つ');
    expect(find.ancestor(of: bar, matching: find.byType(RasqPageHeader)), findsOneWidget);
    expect([for (final i in tester.widget<RasqActionBar>(bar).items) i.id], ['reply']);
  });
}
