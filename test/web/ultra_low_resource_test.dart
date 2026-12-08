@TestOn('browser')
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_runtime/plugin_runtime.dart' show TimelineBadge;
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/navigation.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/backend/orgate_client.dart';
import 'package:rasq_client/features/home/home_screen.dart';
import 'package:rasq_client/features/home/timeline_providers.dart';
import 'package:rasq_client/features/nodeprog/tiny_timeline_config.dart';
import 'package:rasq_client/features/settings/low_resource_mode.dart';
import 'package:rasq_client/mock/mock_data.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_client/shell/third_column.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import '../support/fakes.dart';

void main() {
  group('極低リソース Web 版', () {
    testWidgets('iPad 幅でも一列だけ出し、開いていない画面を破棄する', (tester) async {
      tester.view.physicalSize = const Size(1024, 768);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final session = fakeSession();
      final plugin = FakeSnsPlugin(posts: (_) => const []);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            centralBaseUrlProvider.overrideWithValue(null),
            orgateBaseUrlProvider.overrideWithValue(null),
            sessionStorageProvider.overrideWithValue(
              MemorySessionStorage({
                SessionsNotifier.storageKey: jsonEncode({
                  'sessions': [session.toJson()],
                  'current': session.account.key,
                }),
                '$lowResourceArea.v1': jsonEncode({lowResourceKey: false}),
              }),
            ),
            pluginRegistryProvider.overrideWithValue(
              PluginRegistry()..register(plugin),
            ),
          ],
          child: const RasqApp(),
        ),
      );
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(RasqApp)),
      );
      expect(container.read(lowResourceModeProvider), isTrue);
      expect(PaintingBinding.instance.imageCache.maximumSizeBytes, 8 << 20);
      expect(PaintingBinding.instance.imageCache.maximumSize, 48);
      expect(find.byKey(const ValueKey('shell.footer')), findsOneWidget);
      expect(find.byType(HomeScreen), findsOneWidget);

      final router = container.read(routerProvider);
      final home = timelineProvider(TimelineKind.home);
      final social = timelineProvider(TimelineKind.social);
      final socialRow = find.byKey(
        const ValueKey('tl.view.social'),
        skipOffstage: false,
      );
      expect(find.byType(TabBarView), findsNothing);
      expect(container.exists(home), isTrue);
      expect(container.exists(social), isFalse);

      await tester.tap(find.byKey(const ValueKey('home.timeline.settings')));
      await tester.pumpAndSettle();
      final config = find.byType(TinyTimelineConfigScreen);
      expect(config, findsOneWidget);
      expect(tester.widget<TinyTimelineConfigScreen>(config).kind.id, TimelineKind.home.id);
      final algorithmButton = tester.widget<TextButton>(
        find.byKey(const ValueKey('tiny.tl.addAlgorithm')),
      );
      expect(algorithmButton.onPressed, isNull);
      final source = find.byKey(const ValueKey('tiny.tl.source'));
      final addSource = find.byKey(const ValueKey('tiny.tl.addSource'));
      final calls = plugin.opened.expand((s) => s.timelineKindsFetched).length;
      for (final (index, kind) in [
        (1, TimelineKind.social),
        (0, TimelineKind.home),
        (1, TimelineKind.social),
      ]) {
        await tester.tap(addSource);
        await tester.pumpAndSettle();
        final options = find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(ListTile),
        );
        await tester.tap(options.at(index));
        await tester.pumpAndSettle();
        expect(source, findsOneWidget);
        expect(
          (tester.widget<ListTile>(source).title! as Text).data,
          kind.label,
        );
        expect(
          container
              .read(
                tinyTimelineSourceProvider((
                  TimelineKind.home,
                  session.account.key,
                )),
              )
              .value
              ?.kindId,
          kind.id,
        );
      }
      router.pop();
      await tester.pumpAndSettle();
      final newCalls = plugin.opened
          .expand((s) => s.timelineKindsFetched)
          .skip(calls);
      expect(newCalls, isNotEmpty);
      expect(newCalls.last, TimelineKind.social.id);
      expect(container.exists(social), isFalse);

      final tabBar = find.descendant(
        of: find.byKey(const ValueKey('home.timeline.tabs')),
        matching: find.byType(Tab),
      );
      await tester.tap(tabBar.first);
      await tester.pumpAndSettle();
      expect(
        router.routerDelegate.currentConfiguration.uri.queryParameters['tl'],
        TimelineKind.social.id,
      );
      expect(socialRow, findsOneWidget);
      expect(
        find.byKey(const ValueKey('tl.view.home'), skipOffstage: false),
        findsNothing,
      );
      expect(container.exists(home), isFalse);
      expect(container.exists(social), isTrue);

      final post = MockData.timeline(session.account).first;
      tester.element(find.byType(HomeScreen)).pushPost(post);
      await tester.pumpAndSettle();
      expect(container.read(thirdColumnProvider), isNull);
      expect(
        visibleLocationOf(router.routerDelegate.currentConfiguration),
        startsWith('/home/post/'),
      );
      router.pop();
      await tester.pumpAndSettle();
      expect(socialRow, findsOneWidget);
      router.go('${Routes.home}?tl=nonexistent');
      await tester.pumpAndSettle();
      expect(container.exists(home), isTrue);
      expect(container.exists(social), isFalse);
      router.go('${Routes.home}?tl=social');
      await tester.pumpAndSettle();
      expect(container.exists(home), isFalse);
      expect(socialRow, findsOneWidget);

      router.go(Routes.notifications);
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen, skipOffstage: false), findsNothing);
      router.go(Routes.home);
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      // ブラウザのテストには WASM Worker の初期化スクリプトがない。
      // アプリを閉じてから初期化の期限まで仮想時計を進める。
      await tester.pump(const Duration(seconds: 16));
    });

    testWidgets('添付を自動で描画せず、センシティブな添付は確認後に開く', (tester) async {
      final url = Uri.parse('https://example.invalid/photo.jpg');
      final opened = <int>[];
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [RasqDesignL10nDelegate(0)],
          home: Scaffold(
            body: RasqMediaGrid(
              items: [
                MediaItem(id: 'photo', type: MediaType.image, url: url),
                MediaItem(
                  id: 'sensitive',
                  type: MediaType.image,
                  url: url,
                  sensitive: true,
                ),
              ],
              onTapTile: opened.add,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Image), findsNothing);
      expect(opened, isEmpty);

      await tester.tap(find.byKey(const ValueKey('media.open.photo')));
      final sensitive = find.byKey(const ValueKey('media.open.sensitive'));
      await tester.tap(sensitive);
      await tester.pumpAndSettle();
      expect(opened, [0]);
      expect(find.byType(Image), findsNothing);
      await tester.tap(sensitive);
      expect(opened, [0, 1]);
    });

    test('上限に達したら投稿と関連バッジを落とし、続きの取得を止める', () {
      final posts = MockData.timeline(fakeSession().account).take(3).toList();
      expect(posts, hasLength(3));
      final state = TimelineState(
        posts: posts,
        cursor: 'next',
        badges: {
          for (final post in posts) post.id: const TimelineBadge(text: 'badge'),
        },
      );
      expect(state.withPostLimit(4), same(state));
      final bounded = state.withPostLimit(2);
      expect(bounded.posts, posts.take(2));
      expect(bounded.hasMore, isFalse);
      expect(bounded.badges.keys, posts.take(2).map((p) => p.id));
    });
  }, skip: !rasqUltraLowResource);
}
