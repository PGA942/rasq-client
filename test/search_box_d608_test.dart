import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/l10n/l10n.dart' show appL10n;
import 'package:rasq_client/features/home/post_row.dart';
import 'package:rasq_client/features/search/search_filter.dart';
import 'package:rasq_client/features/search/search_filter_bar_view.dart';
import 'package:rasq_client/features/search/search_history.dart';
import 'package:rasq_client/features/search/search_recent_users.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

/// 検索欄の作り (D-608): 入力欄 + ×(字があるときだけ)、「検索の設定 ∨」= 下に付く FOW、最近の人の列、履歴 / トレンドの言葉を 1 行ずつ。
void main() {
  const acc = AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'me');
  const author = UserSummary(id: 'u1', account: AccountId(kind: SnsKind.misskey, instance: 'other.test', handle: 'hana'), displayName: 'はな');

  Future<(ProviderContainer, List<String>)> pump(WidgetTester tester, {bool recent = true, MemorySessionStorage? storage}) async {
    final submitted = <String>[];
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final manager = OverlayManager();
    await tester.pumpWidget(ProviderScope(
      overrides: [sessionStorageProvider.overrideWithValue(storage ?? MemorySessionStorage()), overlayManagerProvider.overrideWithValue(manager)],
      child: MaterialApp(
        theme: RasqTheme.light(),
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: OverlayHost(
          manager: manager,
          child: Scaffold(
            body: Column(children: [
              Padding(padding: const EdgeInsets.all(8), child: SearchFilterBox(controller: controller, genreCandidates: const ['宇宙', '映画'], showRecentUsers: recent, onSubmitted: submitted.add)),
              Expanded(child: Container(key: const ValueKey('outside'), color: Colors.transparent)),
            ]),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    return (ProviderScope.containerOf(tester.element(find.byType(SearchFilterBox))), submitted);
  }

  testWidgets('× は字があるときだけ出て、押すと消す。開いた欄は角丸 (D-623)', (tester) async {
    await pump(tester);
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('rasq.search.clear')), findsNothing);
    await tester.enterText(find.byType(TextField), '猫');
    await tester.pump();
    expect(find.byKey(const ValueKey('rasq.search.clear')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('rasq.search.clear')));
    await tester.pump();
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
    expect(find.byKey(const ValueKey('rasq.search.clear')), findsNothing);
    final box = tester.widget<AnimatedContainer>(find.descendant(of: find.byType(RasqExpandableSearchBox), matching: find.byType(AnimatedContainer)).first);
    expect((box.decoration! as BoxDecoration).borderRadius, BorderRadius.circular(RasqSizes.radiusMd));
  });

  testWidgets('言葉は 1 行ずつ。未入力なら押した言葉でそのまま探し、入力中ならその言葉で絞り込む。最近の検索とトレンドで印が違う', (tester) async {
    final (c, submitted) = await pump(tester);
    await c.read(searchHistoryProvider.notifier).record('映画');
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    final a = tester.getRect(find.byKey(const ValueKey('search.word.宇宙')));
    final b = tester.getRect(find.byKey(const ValueKey('search.word.映画')));
    expect(b.top, greaterThanOrEqualTo(a.bottom), reason: '1 行ずつ');
    expect(find.descendant(of: find.byKey(const ValueKey('search.word.映画')), matching: find.byIcon(Icons.history)), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('search.word.宇宙')), matching: find.byIcon(Icons.trending_up)), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('search.word.宇宙')));
    await tester.pumpAndSettle();
    expect(submitted, ['宇宙']);
    expect(c.read(searchFilterProvider).genres, isEmpty);

    await tester.tap(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'ロケット');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('search.word.映画')));
    await tester.pumpAndSettle();
    expect(submitted, ['宇宙'], reason: '入力中は探さない');
    expect(c.read(searchFilterProvider).genres, {'映画'});
    expect(find.descendant(of: find.byKey(const ValueKey('search.word.映画')), matching: find.byIcon(Icons.check)), findsOneWidget);
  });

  testWidgets('最近の人: アイコン + 名前 + アカウント名、右上の × で外す。検索のタイムラインでは出さない', (tester) async {
    final storage = MemorySessionStorage({
      RecentSearchUsers.storageKey: jsonEncode([RecentSearchUser(user: author, via: acc.key).toJson()]),
    });
    await pump(tester, storage: storage);
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    final tile = find.byKey(ValueKey('search.recentUser.${author.key}'));
    expect(tile, findsOneWidget);
    expect(find.descendant(of: tile, matching: find.text('はな')), findsOneWidget);
    expect(find.descendant(of: tile, matching: find.text('@hana')), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('search.recentUser.remove.${author.key}')));
    await tester.pumpAndSettle();
    expect(tile, findsNothing);

    await pump(tester, recent: false, storage: MemorySessionStorage({
      RecentSearchUsers.storageKey: jsonEncode([RecentSearchUser(user: author, via: acc.key).toJson()]),
    }));
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('search.recentUsers')), findsNothing);
  });

  testWidgets('検索の設定 ∨ は下に付く FOW。外を押すと閉じ、最近の人を消せる', (tester) async {
    final (c, _) = await pump(tester);
    // 外を押すと閉じる。
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('search.settings')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('search.settings.clearHistory')), findsOneWidget);
    await tester.tapAt(const Offset(20, 580));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('search.settings.clearHistory')), findsNothing);
    await c.read(recentSearchUsersProvider.notifier).record(author, via: acc.key);
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('search.settings')));
    await tester.pumpAndSettle();
    final clear = find.byKey(const ValueKey('search.settings.clearUsers'));
    expect(clear, findsOneWidget);
    expect(tester.getRect(clear).top, greaterThan(tester.getRect(find.byKey(const ValueKey('search.settings'))).bottom), reason: 'ボタンの下に付く');
    await tester.ensureVisible(clear);
    await tester.pumpAndSettle();
    await tester.tap(clear);
    await tester.pumpAndSettle();
    expect(c.read(recentSearchUsersProvider), isEmpty);
    expect(clear, findsNothing);
  });

  testWidgets('D-623: 設定を開いても欄は畳まない。消す 2 つは > なしの赤い文字。閉じても欄は開いたまま', (tester) async {
    await pump(tester);
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('search.settings')));
    await tester.pumpAndSettle();
    // フォーカスが外れても、欄(⚙ のある行)は残る。
    expect(find.byKey(const ValueKey('search.settings')), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    final error = Theme.of(tester.element(find.byType(TextField))).colorScheme.error;
    for (final k in ['search.settings.clearHistory', 'search.settings.clearUsers']) {
      final tile = tester.widget<RasqListTile>(find.byKey(ValueKey(k)));
      expect(tile.chevron, isFalse, reason: '$k に > は付けない');
      expect(tile.titleColor, error, reason: '$k は赤');
    }
    await tester.tapAt(const Offset(20, 580));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('search.settings.clearHistory')), findsNothing);
    expect(find.byKey(const ValueKey('search.settings')), findsOneWidget, reason: '閉じたあとも開いたまま');
  });

  testWidgets('D-866: 指向性 / 刺激性とトレンドのプラグインは「準備中」でなく、その設定へ', (tester) async {
    // 指向性 / 刺激性: トレンドと同じシート(trend.tendency)。
    var (c, _) = await pump(tester);
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('search.settings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('search.settings.tendency')));
    await tester.pumpAndSettle();
    expect(find.text(appL10n.searchSettingsComingSoon), findsNothing);
    expect(find.byKey(const ValueKey('search.settings.tendency')), findsNothing, reason: '押したら FOW を閉じる');
    expect(find.byKey(const Key('trend.tendency.share')), findsOneWidget, reason: '指向性 / 刺激性のシート');
    await tester.pumpWidget(const SizedBox());

    // トレンドのプラグイン: 設定の DSL の画面へ。
    (c, _) = await pump(tester);
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('search.settings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('search.settings.trendPlugins')));
    await tester.pumpAndSettle();
    expect(find.text(appL10n.searchSettingsComingSoon), findsNothing);
    expect(c.read(routerProvider).routeInformationProvider.value.uri.toString(), '${Routes.settings}/dsl/plugins.trend');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('D-623: 履歴の言葉は横にスワイプで消える。トレンドの言葉は消せない', (tester) async {
    final (c, _) = await pump(tester);
    await c.read(searchHistoryProvider.notifier).record('映画');
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    await tester.drag(find.byKey(const ValueKey('search.word.宇宙')), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('search.word.宇宙')), findsOneWidget, reason: 'トレンドは残る');
    await tester.drag(find.byKey(const ValueKey('search.word.映画')), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(c.read(searchHistoryProvider).map((e) => e.query), isNot(contains('映画')));
  });

  test('最近の人は新しい順・同じ人は 1 人・JSON で戻る', () async {
    final c = ProviderContainer(overrides: [sessionStorageProvider.overrideWithValue(MemorySessionStorage())]);
    addTearDown(c.dispose);
    final n = c.read(recentSearchUsersProvider.notifier);
    const other = UserSummary(id: 'u2', account: acc, displayName: 'me');
    await n.record(author, via: acc.key);
    await n.record(other);
    await n.record(author, via: acc.key);
    expect([for (final e in c.read(recentSearchUsersProvider)) e.user.id], ['u1', 'u2']);
    final back = RecentSearchUser.fromJson(jsonDecode(jsonEncode(c.read(recentSearchUsersProvider).first.toJson())));
    expect(back!.user.key, author.key);
    expect(back.via, acc.key);
    expect(back.user.displayName, 'はな');
  });

  testWidgets('検索のタイムラインの中で投稿にアクションすると、その人を最近の人に入れる(外の TL では入れない)', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final me = fakeSession().account;
    Post post(String id) => Post(id: id, account: me, author: author, createdAt: DateTime(2026, 11, 1), body: '本文 $id');
    final storage = MemorySessionStorage({SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': me.key})});
    final registry = PluginRegistry()..register(FakeSnsPlugin(posts: (_) => const []));
    late ProviderContainer c;
    var performed = 0;
    await tester.pumpWidget(ProviderScope(
      overrides: [sessionStorageProvider.overrideWithValue(storage), pluginRegistryProvider.overrideWithValue(registry)],
      child: Consumer(builder: (context, ref, _) {
        c = ProviderScope.containerOf(context);
        final actions = ref.watch(currentSnsSessionProvider)?.actions ?? const <ActionDescriptor>[];
        return MaterialApp(
          home: Scaffold(
            body: ListView(children: [
              PostRow(key: const ValueKey('outside.row'), post: post('a'), actions: actions, onAction: (_, {args = const {}}) async => performed++),
              SearchActionScope(
                onAction: (u, via) => ref.read(recentSearchUsersProvider.notifier).record(u, via: via),
                child: PostRow(key: const ValueKey('search.row'), post: post('b'), actions: actions, onAction: (_, {args = const {}}) async => performed++),
              ),
            ]),
          ),
        );
      }),
    ));
    await tester.pumpAndSettle();
    Finder like(String row) => find.descendant(of: find.byKey(ValueKey(row)), matching: find.byTooltip('リアクション')).first;
    await tester.tap(like('outside.row'));
    await tester.pumpAndSettle();
    expect(performed, 1);
    expect(c.read(recentSearchUsersProvider), isEmpty, reason: '検索の外の TL では入れない');
    await tester.tap(like('search.row'));
    await tester.pumpAndSettle();
    expect(performed, 2);
    expect(c.read(recentSearchUsersProvider).single.user.key, author.key);
    expect(c.read(recentSearchUsersProvider).single.via, me.key);
  });
}
