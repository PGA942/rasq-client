import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/navigation.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/features/post/open_link.dart' show openRasqLinksInAppProvider;
import 'package:rasq_client/features/post/post_detail_screen.dart';
import 'package:rasq_client/features/users/user_page_screen.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_client/shell/third_column.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

// D-705: 全画面の画面(メディア / Safari などからの共有リンクの着地)の上から開いても、幅の広い画面ではカラムの分割を保つ。
void main() {
  final viewer = fakeSession().account;
  final author = UserSummary(id: 'u', account: viewer, displayName: '作者');
  final post = Post(id: 'abc123', account: viewer, author: author, createdAt: DateTime(2026, 11, 26), body: '共有された投稿');

  Future<ProviderContainer> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(2400, 1600); // 1200x800 論理
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final storage = MemorySessionStorage({
      SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key}),
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(storage),
        pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: (_) => [post]))),
        openRasqLinksInAppProvider.overrideWith((ref) async => true),
      ],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
  }

  String visible(ProviderContainer c) => visibleLocationOf(c.read(routerProvider).routerDelegate.currentConfiguration);
  Finder inCol3(Type t) => find.descendant(of: find.byType(ThirdColumnView), matching: find.byType(t));

  testWidgets('共有リンクの着地 → 着地を閉じてホームのまま、投稿は第3カラム', (tester) async {
    final c = await pump(tester);
    c.read(routerProvider).push('${Routes.openLink}#p/misskey/example.test/abc123');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('openLink.screen')), findsNothing);
    expect(inCol3(PostDetailScreen), findsOneWidget);
    expect(visible(c), startsWith(Routes.home));
    expect(c.read(thirdColumnProvider)?.location, '${Routes.home}/post/abc123');
  });

  testWidgets('全画面のページの上からユーザーを開く → 全画面を閉じ、第3カラムに', (tester) async {
    final c = await pump(tester);
    c.read(routerProvider).push('/post/abc123', extra: post);
    await tester.pumpAndSettle();
    expect(visible(c), '/post/abc123');
    tester.element(find.byType(PostDetailScreen).last).pushUser(author);
    await tester.pumpAndSettle();
    expect(visible(c), startsWith(Routes.home));
    expect(inCol3(UserPageScreen), findsOneWidget);
  });

  testWidgets('狭い画面は今までどおり全画面で開く', (tester) async {
    final c = await pump(tester);
    tester.view.physicalSize = const Size(800, 1600);
    await tester.pumpAndSettle();
    c.read(routerProvider).push('/post/abc123', extra: post);
    await tester.pumpAndSettle();
    tester.element(find.byType(PostDetailScreen).last).pushUser(author);
    await tester.pumpAndSettle();
    expect(visible(c), startsWith('/user/'));
  });
}
