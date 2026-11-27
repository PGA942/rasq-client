import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/features/post/open_link.dart' show externalUrlLauncherProvider;
import 'package:rasq_client/features/users/user_page_screen.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

// D-724: ユーザーのページのアカウントの切り替えと「元のサーバーで表示」。
void main() {
  final me = fakeSession().account;
  const remote = AccountId(kind: SnsKind.misskey, instance: 'remote.test', handle: 'bob');
  final bob = UserSummary(id: 'bob1', account: remote, displayName: 'ボブ');
  final local = UserSummary(id: 'al1', account: me, displayName: 'アリス');

  Future<(ProviderContainer, List<Uri>)> pump(WidgetTester tester, UserSummary u) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final storage = MemorySessionStorage({SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': me.key})});
    final opened = <Uri>[];
    final posts = [Post(id: 'p1', account: me, author: bob, createdAt: DateTime(2026), body: 'x'), Post(id: 'p2', account: me, author: local, createdAt: DateTime(2026), body: 'y')];
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(storage),
        pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: (_) => posts))),
        externalUrlLauncherProvider.overrideWithValue((u) async => opened.add(u)),
      ],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
    final c = ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
    c.read(routerProvider).push('/user/${u.id}?account=${Uri.encodeQueryComponent(me.key)}', extra: u);
    await tester.pumpAndSettle();
    expect(find.byType(UserPageScreen), findsOneWidget);
    return (c, opened);
  }

  testWidgets('ほかのサーバーの人: アカウントのボタンと「元のサーバーで表示」。そのサーバーのアカウントが無ければブラウザでプロフィール', (tester) async {
    final (_, opened) = await pump(tester, bob);
    expect(find.byKey(const ValueKey('user.accountButton')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('user.showOnOrigin')));
    await tester.pumpAndSettle();
    expect(opened.single, Uri.parse('https://remote.test/@bob'));
  });

  testWidgets('同じサーバーの人には「元のサーバーで表示」を出さない', (tester) async {
    await pump(tester, local);
    expect(find.byKey(const ValueKey('user.showOnOrigin')), findsNothing);
    expect(find.byKey(const ValueKey('user.accountButton')), findsOneWidget);
  });

  test('切り替えの置き場: 元に戻すと消える', () {
    final c = ProviderContainer.test();
    c.read(userAccountSwitchProvider.notifier).set('bob1@x', (userId: 'b2', account: 'y'));
    expect(c.read(userAccountSwitchProvider)['bob1@x']?.userId, 'b2');
    c.read(userAccountSwitchProvider.notifier).set('bob1@x', null);
    expect(c.read(userAccountSwitchProvider), isEmpty);
  });
}
