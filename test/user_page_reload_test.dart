import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/features/users/user_page_screen.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

/// SNS のユーザーページの再読み込み (D-899 → D-902): 投稿のタブの上の「新しい投稿を読み込む」と、ヘッダーより上まで引っ張る。
/// ヘッダーには「元のサーバーで表示」と「…」だけ(再読み込み / DM のボタンは無い)。
void main() {
  const alice = UserSummary(id: 'u-alice', account: AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'alice'), displayName: 'アリス');

  testWidgets('タブの上のタイルで、プロフィールと投稿を取り直す(新しい投稿が出る)', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final storage = MemorySessionStorage({
      SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key}),
    });
    final all = [Post(id: 'a1', account: fakeSession().account, author: alice, createdAt: DateTime(2026, 12, 1), body: '前からある投稿')];
    final plugin = FakeSnsPlugin(posts: (_) => all);
    await tester.pumpWidget(ProviderScope(
      overrides: [sessionStorageProvider.overrideWithValue(storage), pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(plugin))],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
    final c = ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
    c.read(routerProvider).push('/user/${alice.id}', extra: alice);
    await tester.pumpAndSettle();
    expect(find.byType(UserPageScreen), findsOneWidget);
    expect(find.text('前からある投稿'), findsOneWidget);
    final session = plugin.opened.first;
    final before = session.userPostsFetches;
    session.prepend(Post(id: 'a2', account: fakeSession().account, author: alice, createdAt: DateTime(2026, 12, 11), body: 'あとから足した投稿'));
    expect(find.text('あとから足した投稿'), findsNothing);
    expect(find.byKey(const ValueKey('user.reload')), findsNothing);
    expect(find.byKey(const ValueKey('user.dm')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('user.reloadTile.posts')));
    await tester.pumpAndSettle();
    expect(session.userPostsFetches, greaterThan(before));
    expect(find.text('あとから足した投稿'), findsOneWidget);
    // ヘッダーより上まで引っ張っても取り直す。
    final again = session.userPostsFetches;
    await tester.fling(find.byKey(const ValueKey('user.posts.posts')), const Offset(0, 500), 1500);
    await tester.pumpAndSettle();
    expect(session.userPostsFetches, greaterThan(again));
  });
}
