import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/features/search/search_recent_users.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/mock/mock_data.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

void main() {
  testWidgets('DM 新規メッセージ (D-045/D-046): + FAB → ユーザー検索 → コンポーザー付きルーム', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final storage = MemorySessionStorage({
      SessionsNotifier.storageKey: jsonEncode({
        'sessions': [fakeSession().toJson()],
        'current': fakeSession().account.key,
      }),
    });
    final registry = PluginRegistry()..register(FakeSnsPlugin(posts: MockData.timeline));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(storage),
        pluginRegistryProvider.overrideWithValue(registry),
      ],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('DM'));
    await tester.pumpAndSettle();

    // 投稿と同じ + ボタン(FAB)。
    await tester.tap(find.byTooltip('新規メッセージ'));
    await tester.pumpAndSettle();
    expect(find.text('新規メッセージ'), findsOneWidget); // シート見出し

    final target = MockData.timeline(fakeSession().account).first.author;
    // FOW の中に、検索の入力欄と「最近の人」の横の並び(打つと候補に替わる、2026-11-26)。
    final c = ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
    expect(find.byKey(const ValueKey('dm.userSearch.input')), findsOneWidget);
    await c.read(recentSearchUsersProvider.notifier).record(target);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('dm.userSearch.recent')), findsOneWidget);
    expect(find.byKey(ValueKey('dm.userSearch.user.${target.id}')), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, target.displayName);
    await tester.pumpAndSettle();
    await tester.tap(find.text('@${target.handle}').last);
    await tester.pumpAndSettle();

    // 既存ルームが無くても常駐 stick コンポーザー (D-050) 付きで開く。
    expect(find.text('メッセージを入力..'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, '送信'), findsOneWidget);
  });
}
