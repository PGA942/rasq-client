import 'dart:convert';

import 'package:flutter/material.dart' hide Page;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/backend/orgate_client.dart';
import 'package:rasq_client/backend/rasq_account.dart' show currentCentralAccountIdProvider;
import 'package:rasq_client/backend/rasq_account_page_api.dart' show RasqAccountPageApi, rasqAccountPageApiProvider;
import 'package:rasq_client/features/child_safe/child_gate.dart';
import 'package:rasq_client/features/child_safe/child_safe_policy.dart';
import 'package:rasq_client/features/child_safe/child_safe_providers.dart' show childGateProvider;
import 'package:rasq_client/features/search/search_history.dart' show searchChipsProvider;
import 'package:rasq_client/features/trend/trend_providers.dart';
import 'package:rasq_client/features/trend/trend_screen.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

/// 検索結果の「ユーザー」タブ (D-602): トレンドの人(タグの投稿の作者)に、その言葉で SNS の `searchUsers` を引いた人を足す
/// (見守りの口を通す)。RASQ アカウントにログイン中なら Central の `searchAccounts` も(RASQ の印、§5 Q8)。
void main() {
  const me = AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'tester');
  const alice = UserSummary(id: 'alice', account: AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'alice'), displayName: 'アリス');
  const fan = UserSummary(id: 'fan', account: AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'fan'), displayName: '宇宙ファン');
  final session = AccountSession(account: me, pluginId: 'test.fake', token: 't', createdAt: DateTime(2026));
  List<Post> posts(AccountId v) => [
        Post(id: 'p1', account: v, author: alice, createdAt: DateTime(2026, 11, 18, 10), body: '#宇宙 の話', reactions: const {'👍': 3}),
        // 宇宙ファンはタグの投稿をしていない(トレンドの人には居ない)。
        Post(id: 'p2', account: v, author: fan, createdAt: DateTime(2026, 11, 18, 9), body: 'こんにちは'),
      ];
  ChildGate kid({Map<String, bool>? search}) => ChildGate(
        state: ChildSafeState(managed: true, state: 'active', policy: ChildSafePolicy(allow: ChildSafeAllow(search: search))),
        now: DateTime(2026, 11, 18, 12),
      );
  RasqAccountPageApi rasqApi(List<Map<String, Object?>> hits) {
    final mock = MockClient((req) async => req.url.path.endsWith('/accounts/search')
        ? http.Response.bytes(utf8.encode(jsonEncode(hits)), 200, headers: {'content-type': 'application/json'})
        : http.Response('{}', 404));
    return RasqAccountPageApi(OrgateClient(baseUrl: Uri.parse('https://central.test'), httpClient: mock));
  }

  List<Override> base({ChildGate? gate, RasqAccountPageApi? rasq}) => [
        sessionStorageProvider.overrideWithValue(MemorySessionStorage({
          SessionsNotifier.storageKey: jsonEncode({'sessions': [session.toJson()], 'current': me.key}),
        })),
        pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: posts))),
        childGateProvider.overrideWithValue(gate ?? ChildGate.off),
        if (rasq != null) ...[
          currentCentralAccountIdProvider.overrideWithValue('acc-1'),
          rasqAccountPageApiProvider.overrideWithValue(rasq),
        ],
      ];

  Future<TrendFoundUsers> found(ProviderContainer c, String tag) async {
    await c.read(sessionsProvider.future);
    final p = trendFoundUsersProvider((tag: tag, account: null));
    final sub = c.listen(p, (_, _) {});
    addTearDown(sub.close);
    return c.read(p.future);
  }

  test('SNS の searchUsers の人を引く。RASQ はログイン中だけ', () async {
    final c = ProviderContainer(overrides: base());
    addTearDown(c.dispose);
    final r = await found(c, '#宇宙');
    expect(r.sns.map((u) => u.id), ['fan']);
    expect(r.rasq, isEmpty, reason: 'RASQ アカウントにログインしていない');

    final c2 = ProviderContainer(overrides: base(rasq: rasqApi([{'id': 'r1', 'handle': 'sora', 'displayName': '宇宙の人'}])));
    addTearDown(c2.dispose);
    final r2 = await found(c2, '宇宙');
    expect(r2.rasq.map((a) => a.handle), ['sora']);
  });

  test('見守りでユーザーの検索を止めていれば、SNS も RASQ も出さない', () async {
    final c = ProviderContainer(overrides: base(gate: kid(search: {'users': false}), rasq: rasqApi([{'id': 'r1', 'handle': 'sora', 'displayName': '宇宙の人'}])));
    addTearDown(c.dispose);
    final r = await found(c, '宇宙');
    expect(r.sns, isEmpty);
    expect(r.rasq, isEmpty);
  });

  testWidgets('検索ホームで探す → ユーザータブに、トレンドの人が先・トレンドに居ない人と RASQ アカウント(印つき)が後ろ。チップもその言葉に', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(overrides: base(rasq: rasqApi([{'id': 'r1', 'handle': 'sora', 'displayName': '宇宙の人'}])), child: const RasqApp()));
    await tester.pumpAndSettle();
    final c = ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
    c.read(routerProvider).go(Routes.search);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '宇宙');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.byType(TrendScreen), findsOneWidget);
    // 同時検索の履歴 (D-600): 検索した言葉がチップに入る(トレンドは 1 つだけなので後ろに足す)。
    expect(c.read(searchChipsProvider)?.slots, ['打上会', '宇宙']);

    await tester.tap(find.descendant(of: find.byType(TrendScreen), matching: find.text('ユーザー')));
    await tester.pumpAndSettle();
    final screen = find.byType(TrendScreen);
    final aliceRow = find.descendant(of: screen, matching: find.text('アリス'));
    final fanRow = find.descendant(of: screen, matching: find.text('宇宙ファン'));
    expect(aliceRow, findsOneWidget, reason: 'トレンドの人');
    expect(fanRow, findsOneWidget, reason: 'トレンドに居ない名前の人も出る');
    expect(tester.getTopLeft(aliceRow).dy, lessThan(tester.getTopLeft(fanRow).dy), reason: 'トレンドの人が先');
    final rasqRow = find.byKey(const ValueKey('trend.users.rasq.sora'));
    expect(rasqRow, findsOneWidget);
    expect(find.descendant(of: rasqRow, matching: find.text('RASQ')), findsOneWidget);
    expect(tester.getTopLeft(fanRow).dy, lessThan(tester.getTopLeft(rasqRow).dy));
  });
}
