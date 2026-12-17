import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/features/store/store_manage_screen.dart';
import 'package:rasq_client/features/store/store_providers.dart';
import 'package:rasq_client/mock/mock_data.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_client/shell/page_panes.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';
import 'package:rasq_models/rasq_models.dart';

import 'support/fake_store_client.dart';
import 'support/fakes.dart';

/// D-925: 幅の広い画面では、ブックマーク / リスト / ストアのホームを 2 カラムに。FOW の列もそのカラム。
void main() {
  final second = AccountSession(account: const AccountId(kind: SnsKind.misskey, instance: 'other.test', handle: 'hanako'), pluginId: 'test.fake', token: 't2', createdAt: DateTime(2026, 9, 1), displayName: 'ハナコ');

  Future<ProviderContainer> pump(WidgetTester tester, {bool wide = true}) async {
    tester.view.physicalSize = wide ? const Size(2732, 2048) : const Size(1080, 2340);
    tester.view.devicePixelRatio = wide ? 2 : 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(MemorySessionStorage({
          SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson(), second.toJson()], 'current': fakeSession().account.key}),
        })),
        pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: MockData.timeline))),
        storeClientProvider.overrideWithValue(FakeStoreClient()),
      ],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
  }

  testWidgets('リスト: 左に すべて / アカウントごと のタイル、右は選んだものだけ(右にタブは出さない)。FOW の列は 2 つのカラム', (tester) async {
    final c = await pump(tester);
    c.read(routerProvider).push(Routes.lists);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pagePanes')), findsOneWidget);
    expect(find.byKey(const ValueKey('lists.tabs')), findsNothing);
    expect(find.byKey(const ValueKey('lists.pane.all')), findsOneWidget);
    expect(find.byKey(ValueKey('lists.pane.${second.account.key}')), findsOneWidget);
    // 最初は今のアカウント。
    expect(find.text('Fediverse Banner'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('lists.pane.all')));
    await tester.pumpAndSettle();
    expect(find.text('@hanako@other.test'), findsOneWidget);
    final slots = pagePanesFowSlots();
    expect(slots, hasLength(2));
    expect(slots![0].width, lessThan(slots[1].width), reason: '左が小さいカラム');
  });

  testWidgets('ブックマーク: 左にアカウントのタイル、右は選んだアカウント', (tester) async {
    final c = await pump(tester);
    c.read(routerProvider).push(Routes.bookmarks);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('bookmarks.tabs')), findsNothing);
    expect(find.byKey(ValueKey('bookmarks.pane.${fakeSession().account.key}')), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('bookmarks.pane.${second.account.key}')));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('bookmarks.pane.body.${second.account.key}')), findsOneWidget);
  });

  testWidgets('ストア: 左(大きいカラム)= おすすめ + 小さいタイルの新着、右 = プラグインを管理', (tester) async {
    final c = await pump(tester);
    c.read(routerProvider).push(Routes.store);
    await tester.pumpAndSettle();
    expect(find.byType(StoreManageScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('store.home.manage')), findsNothing);
    // 「おすすめ」は運営が選んだカルーセルだけ (D-945)。選んでいなければ出さず、注目の列はトレンドの見出し。
    expect(find.byKey(const ValueKey('store.home.featured')), findsNothing);
    expect(find.byKey(const ValueKey('store.home.trending')), findsOneWidget);
    final slots = pagePanesFowSlots()!;
    expect(slots[0].width, greaterThan(slots[1].width), reason: '左が大きいカラム');
  });

  testWidgets('狭い画面はこれまでどおり(タブ)', (tester) async {
    final c = await pump(tester, wide: false);
    c.read(routerProvider).push(Routes.lists);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pagePanes')), findsNothing);
    expect(find.byKey(const ValueKey('lists.tabs')), findsOneWidget);
    expect(pagePanesFowSlots(), isNull);
  });
}
