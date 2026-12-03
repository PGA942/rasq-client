import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/features/compose/emoji_panel.dart';
import 'package:rasq_client/features/compose/quick_emoji_picker.dart';
import 'package:rasq_client/features/home/reaction_history.dart';
import 'package:rasq_client/features/settings/settings_dsl.dart';
import 'package:rasq_client/mock/mock_data.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

/// D-512: 長押しして滑らせて選ぶ(リアクションのすぐ選べる絵文字 / リノートのバンドル / コンポーザーの絵文字)と、その設定。
/// D-513: ボタンから開く FOW(バンドル / 「…」)はボタンにつながった形。共有は D-521 でふつうのフッター付きの FOW。
void main() {
  late FakeSnsPlugin plugin;
  late MemorySessionStorage storage;

  Future<void> pump(WidgetTester tester, {Map<String, Object?> extra = const {}}) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    storage = MemorySessionStorage({
      SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key}),
      for (final e in extra.entries) e.key: jsonEncode(e.value),
    });
    plugin = FakeSnsPlugin(localEmojis: const {}, posts: (viewer) => [Post(id: 'n1', account: viewer, author: MockData.douglas, createdAt: DateTime.now(), body: 'こんにちは')]);
    await tester.pumpWidget(ProviderScope(
      overrides: [sessionStorageProvider.overrideWithValue(storage), pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(plugin))],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
  }

  List<String?> sent() => [for (final s in plugin.opened) ...s.reactionsSent];
  List<String> performed() => [for (final s in plugin.opened) ...s.performed];

  /// ボタンを長押しして、離さずにいる(パネルが開いたところで止める)。
  Future<TestGesture> hold(WidgetTester tester, Finder button) async {
    final g = await tester.startGesture(tester.getCenter(button));
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    return g;
  }

  String headerText(WidgetTester tester, String id) => tester.widget<Text>(find.byKey(ValueKey('$id.header.text'))).data!;

  group('リアクションの長押し: すぐ選べる絵文字 (D-512)', () {
    testWidgets('長押しでボタンにつながったパネル(検索欄なし)。見出しを隠し、離した絵文字でリアクション', (tester) async {
      await pump(tester);
      final g = await hold(tester, find.byTooltip('リアクション').first);
      expect(find.byType(TetheredPanel), findsOneWidget);
      expect(find.byType(EmojiPanel), findsNothing, reason: 'ピッカー全体(検索欄つき)ではない');
      expect(find.byKey(const ValueKey('quickEmoji.👍')), findsOneWidget, reason: '既定のプリセット');
      expect(find.byKey(const ValueKey('quickEmoji.more')), findsOneWidget);
      expect(find.byKey(const ValueKey('holdSlide.header')), findsNothing);
      expect(find.byKey(const ValueKey('emoji.search')), findsNothing);
      await g.moveTo(tester.getCenter(find.byKey(const ValueKey('quickEmoji.👀'))));
      await tester.pump();
      await g.up();
      await tester.pumpAndSettle();
      expect(sent(), ['👀']);
      expect(find.byType(TetheredPanel), findsNothing);
    });

    testWidgets('滑らせて外で離すと何もしない / 滑らせずに離すと開いたまま →「その他」でピッカー全体', (tester) async {
      await pump(tester);
      var g = await hold(tester, find.byTooltip('リアクション').first);
      await g.moveTo(tester.getCenter(find.byKey(const ValueKey('quickEmoji.🎉'))));
      await tester.pump();
      await g.moveTo(const Offset(20, 760));
      await tester.pump();
      await g.up();
      await tester.pumpAndSettle();
      expect(sent(), isEmpty);
      expect(find.byType(TetheredPanel), findsNothing);

      g = await hold(tester, find.byTooltip('リアクション').first);
      await g.up();
      await tester.pumpAndSettle();
      expect(find.byType(TetheredPanel), findsOneWidget, reason: '滑らせずに離したら開いたまま(タップで選べる)');
      await tester.tap(find.byKey(const ValueKey('quickEmoji.more')));
      await tester.pumpAndSettle();
      expect(find.byType(EmojiPanel), findsOneWidget);
      expect(sent(), isEmpty);
      // D-517: 「その他」のピッカー全体も、同じリアクションのボタンにつながった形(離れた所に出さない)。
      expect(find.byType(TetheredPanel), findsOneWidget);
      expect(find.descendant(of: find.byType(TetheredPanel), matching: find.byType(EmojiPanel)), findsOneWidget);
      final button = tester.getCenter(find.byTooltip('リアクション').first);
      final panel = tester.getRect(find.byKey(kTetherPanelKey));
      expect(panel.left <= button.dx && button.dx <= panel.right, isTrue);
      expect(panel.top - button.dy, inInclusiveRange(0, 16), reason: 'ボタンのすぐ下から');
    });

    testWidgets('予測と設定のプリセットが別の行に並ぶ。設定は保存される', (tester) async {
      await pump(tester, extra: {
        'plugins.reaction.v1': {
          quickEmojisSettingsKey: ['🍣', '🐱'],
        },
      });
      final c = ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
      expect(c.read(quickEmojisProvider), ['🍣', '🐱']);
      await c.read(reactionHistoryProvider.notifier).record('🚀');
      var g = await hold(tester, find.byTooltip('リアクション').first);
      expect(find.byKey(const ValueKey('quickEmoji.👍')), findsNothing, reason: '既定は使わない');
      final prediction = tester.getCenter(find.byKey(const ValueKey('quickEmoji.🚀')));
      final first = tester.getCenter(find.byKey(const ValueKey('quickEmoji.🍣')));
      final next = tester.getCenter(find.byKey(const ValueKey('quickEmoji.🐱')));
      expect(prediction.dy, lessThan(first.dy));
      expect(first.dx, lessThan(next.dx));
      await g.up();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('quickEmoji.🐱')));
      await tester.pumpAndSettle();
      expect(sent(), ['🐱']);

      // 書くと KV に残る(読み直しても同じ)。null で既定に戻る。
      await c.read(settingsAreaProvider(reactionSettingsArea).notifier).set(quickEmojisSettingsKey, ['🔥']);
      final raw = jsonDecode((await storage.read('plugins.reaction.v1'))!) as Map;
      expect(raw[quickEmojisSettingsKey], ['🔥']);
      expect(c.read(quickEmojisProvider), ['🔥']);
      await c.read(settingsAreaProvider(reactionSettingsArea).notifier).set(quickEmojisSettingsKey, null);
      expect(c.read(quickEmojisProvider), defaultQuickEmojis);
      g = await hold(tester, find.byTooltip('リアクション').first);
      expect(find.byKey(const ValueKey('quickEmoji.👍')), findsOneWidget);
      await g.up();
    });

    testWidgets('予測とプリセットをそれぞれ9件まで表示し、外縁で離すまで同じ幅のまま待つ', (tester) async {
      final presets = 'ABCDEFGHIJ'.split('');
      await pump(tester, extra: {'plugins.reaction.v1': {quickEmojisSettingsKey: presets}});
      final c = ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
      for (final e in 'abcdefghij'.split('')) {
        await c.read(reactionHistoryProvider.notifier).record(e);
      }
      final g = await hold(tester, find.byTooltip('リアクション').first);
      expect(find.byType(HoldSlidePicker<String>), findsOneWidget);
      expect(tester.widget<HoldSlidePicker<String>>(find.byType(HoldSlidePicker<String>)).items, hasLength(18));
      final manager = c.read(overlayManagerProvider);
      final entry = manager.entries.firstWhere((e) => e.id == 'fow.emoji');
      final width = tester.getSize(find.byKey(kTetherPanelKey)).width;
      await g.moveTo(tester.getCenter(find.byKey(const ValueKey('quickEmoji.more'))));
      await tester.pump();
      expect(find.byKey(const ValueKey('emoji.search')), findsNothing);
      await g.up();
      await tester.pumpAndSettle();
      expect(manager.entries.firstWhere((e) => e.id == 'fow.emoji'), same(entry));
      expect(tester.getSize(find.byKey(kTetherPanelKey)).width, width);
      final handle = find.byKey(const ValueKey('rasqOverlay.fow.handle.bottom'));
      final previousHeight = tester.getSize(find.byKey(kTetherPanelKey)).height;
      await tester.drag(handle, const Offset(0, 55));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byKey(kTetherPanelKey)).height, greaterThan(previousHeight));

      expect(find.byKey(const ValueKey('emoji.search')), findsOneWidget);
      expect(sent(), isEmpty);
    });

    test('候補の読み上げ名', () {
      expect(emojiShortName(':blob@other.example:'), ':blob:');
      expect(emojiShortName('❤️'), ':heart:');
      expect(emojiShortName('🫠'), '🫠');
    });
  });

  group('リノートの長押し: バンドルを滑らせて選ぶ (D-512)', () {
    testWidgets('長押し → 滑らせて「リノート」で離すとリノート。見出しは指の下の操作の名前', (tester) async {
      await pump(tester);
      final g = await hold(tester, find.byTooltip('リノート').first);
      expect(find.byType(TetheredPanel), findsOneWidget);
      final pickerId = tester.widget<HoldSlidePicker<String>>(find.byType(HoldSlidePicker<String>)).idPrefix;
      await g.moveTo(tester.getCenter(find.byKey(const ValueKey('actionbar.bundle.pick.quote'))));
      await tester.pump();
      expect(headerText(tester, pickerId), '引用ノート');
      await g.moveTo(tester.getCenter(find.byKey(const ValueKey('actionbar.bundle.pick.renote'))));
      await tester.pump();
      expect(headerText(tester, pickerId), 'リノート');
      await g.up();
      await tester.pumpAndSettle();
      expect(performed().where((p) => p.startsWith('renote:n1')), hasLength(1));
      expect(find.byType(TetheredPanel), findsNothing);
    });

    testWidgets('長押し → 「引用ノート」で離すと引用のコンポーザー', (tester) async {
      await pump(tester);
      final g = await hold(tester, find.byTooltip('リノート').first);
      await g.moveTo(tester.getCenter(find.byKey(const ValueKey('actionbar.bundle.pick.quote'))));
      await tester.pump();
      await g.up();
      await tester.pumpAndSettle();
      expect(find.text('引用'), findsOneWidget);
    });
  });

  group('FOW のフッター / ボタンから出る絵文字ピッカー (D-517)', () {
    testWidgets('共有 FOW: 上段を横スクロールして操作し、フッターにリンクを表示する', (tester) async {
      await pump(tester);
      await tester.tap(find.byTooltip('共有').first);
      await tester.pumpAndSettle();
      expect(find.byType(TetheredPanel), findsNothing);
      expect(find.byKey(const ValueKey('post.share.copyLink')), findsOneWidget);
      final panel = find.byWidgetPredicate(isFrontmostFowPanel);
      expect(panel, findsOneWidget);
      // 見出し(アカウントのピル)とハンドルのある、ふつうの FOW。
      expect(find.descendant(of: panel, matching: find.byKey(const ValueKey('rasqOverlay.fow.header'))), findsOneWidget);
      expect(find.descendant(of: panel, matching: find.byKey(const ValueKey('rasqOverlay.fow.handle.top'))), findsOneWidget);
      final footer = find.descendant(of: panel, matching: find.byType(FowFooter));
      expect(footer, findsOneWidget);
      final actions = find.byKey(const ValueKey('post.share.quickActions'));
      final calendar = find.byKey(const ValueKey('post.share.devicePlan'));
      final browser = find.byKey(const ValueKey('post.share.browser'));
      expect(tester.widget<ListView>(actions).scrollDirection, Axis.horizontal);
      expect(find.descendant(of: actions, matching: calendar), findsOneWidget);
      expect(find.descendant(of: actions, matching: browser), findsOneWidget);
      expect(find.descendant(of: footer, matching: browser), findsNothing);
      expect(find.byKey(const ValueKey('post.share.close')), findsNothing);
      expect(tester.getSize(calendar).width, tester.getSize(calendar).height);
      expect(tester.getTopLeft(calendar).dx, lessThan(tester.getTopLeft(browser).dx));
      expect(find.text('カレンダーに追加'), findsOneWidget);
      expect(find.text('外部ブラウザー'), findsOneWidget);
      expect(find.descendant(of: footer, matching: find.byKey(const ValueKey('post.share.link'))), findsOneWidget);
      // フッターはパネルのいちばん下(下付きなのでハンドルは上)。パネルは画面の幅いっぱい・下にドック、高さは 0.6 から。
      final rect = tester.getRect(panel);
      expect(tester.getRect(footer).bottom, closeTo(rect.bottom, 1));
      final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
      expect(rect.width, greaterThan(screen.width - 40));
      expect(rect.top, greaterThan(screen.height * 0.2));
      await tester.tapAt(const Offset(180, 60));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('post.share.copyLink')), findsNothing);
    });

    testWidgets('リアクションのボタンのタップ(予測が無い)でも、ピッカー全体はボタンにつながった形。検索欄でキーボードが出ても見える', (tester) async {
      await pump(tester);
      await tester.tap(find.byTooltip('リアクション').first);
      await tester.pumpAndSettle();
      expect(find.descendant(of: find.byType(TetheredPanel), matching: find.byType(EmojiPanel)), findsOneWidget);
      final field = find.descendant(of: find.byKey(const ValueKey('emoji.search')), matching: find.byType(TextField));
      await tester.tap(field);
      await tester.pump();
      // キーボード(画面の下半分)。ボタンが隠れなければつながったまま上に回り、隠れれば首を外してキーボードの上。
      tester.view.viewInsets = FakeViewPadding(bottom: 1300 * tester.view.devicePixelRatio / 3);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      final keyboardTop = 780 - 1300 / 3;
      expect(tester.getRect(field).bottom, lessThanOrEqualTo(keyboardTop), reason: '検索欄はキーボードの上');
      expect(tester.getRect(find.byKey(kTetherPanelKey)).bottom, lessThanOrEqualTo(keyboardTop + 1));
      expect(tester.testTextInput.hasAnyClients, isTrue, reason: 'フォーカスは外れない(キーボードが閉じない)');
      await tester.enterText(field, 'smile');
      await tester.pumpAndSettle();
      expect(find.byType(EmojiPanel), findsOneWidget);
    });

    testWidgets('コンポーザーの絵文字のボタン: タップ / 長押しの「その他」で、ボタンにつながったピッカー全体が上に開く(下付きのコンポーザーは持ち上げない、2026-11-23)', (tester) async {
      await pump(tester);
      await openHomeComposer(tester);
      await tester.pumpAndSettle();
      final button = find.byKey(const ValueKey('composer.tool.emoji'));
      final input = find.byKey(const ValueKey('composer.input'));
      final inputBefore = tester.getRect(input);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.descendant(of: find.byType(TetheredPanel), matching: find.byType(EmojiPanel)), findsOneWidget);
      final panel = tester.getRect(find.byKey(kTetherPanelKey));
      final b = tester.getCenter(button);
      expect(panel.bottom, lessThan(b.dy), reason: 'ボタンの上に開く');
      expect(b.dy - panel.bottom, lessThan(16));
      expect(tester.getRect(input).top, closeTo(inputBefore.top, 0.5), reason: 'コンポーザーは持ち上げない');
      final manager = ProviderScope.containerOf(tester.element(find.byType(RasqApp))).read(overlayManagerProvider);
      expect(manager.entries.firstWhere((e) => e.id == 'fow.emoji').fow!.tether!.liftOwner, isFalse);
      await tester.tap(find.byKey(const ValueKey('rasqOverlay.tether.hit')));
      await tester.pumpAndSettle();
      expect(find.byType(EmojiPanel), findsNothing);

      // 長押し →「その他」でも同じ形。
      final g = await hold(tester, button);
      await g.moveTo(tester.getCenter(find.byKey(const ValueKey('quickEmoji.more'))));
      await tester.pump();
      await g.up();
      await tester.pumpAndSettle();
      expect(find.descendant(of: find.byType(TetheredPanel), matching: find.byType(EmojiPanel)), findsOneWidget);
      expect(tester.getRect(find.byKey(kTetherPanelKey)).bottom, lessThan(tester.getCenter(button).dy));
    });
  });

  group('ボタンにつながった FOW (D-513)', () {
    testWidgets('リノート(タップ)/ 「…」は、ボタンにつながった形で開き、中身はそのまま(共有は D-521 でふつうの FOW)', (tester) async {
      await pump(tester);
      Future<void> expectTethered(Finder button, Finder inside) async {
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(find.byType(TetheredPanel), findsOneWidget);
        expect(inside, findsOneWidget);
        final panel = tester.getRect(find.byKey(kTetherPanelKey));
        final b = tester.getCenter(button);
        // ボタンのすぐ下(上)に、ボタンの真ん中に寄せて置かれる。
        expect(panel.top > b.dy || panel.bottom < b.dy, isTrue);
        expect(panel.left <= b.dx && b.dx <= panel.right, isTrue);
        // 首(元のボタン)を押すと閉じる。
        await tester.tap(find.byKey(const ValueKey('rasqOverlay.tether.hit')));
        await tester.pumpAndSettle();
        expect(find.byType(TetheredPanel), findsNothing);
      }

      await expectTethered(find.byTooltip('リノート').first, find.byKey(const ValueKey('actionbar.bundle.pick.renote')));
      await expectTethered(find.byTooltip('メニュー').first, find.text('リンクをコピー'));
    });

    testWidgets('コンポーザーの絵文字のボタン: 長押しで上に開き、滑らせて離した絵文字を入れる', (tester) async {
      await pump(tester);
      await openHomeComposer(tester);
      await tester.pumpAndSettle();
      final button = find.byKey(const ValueKey('composer.tool.emoji'));
      final g = await hold(tester, button);
      expect(find.byType(TetheredPanel), findsOneWidget);
      final cell = find.byKey(const ValueKey('quickEmoji.🎉'));
      expect(tester.getCenter(cell).dy, lessThan(tester.getCenter(button).dy), reason: 'バーは下なので上に開く');
      await g.moveTo(tester.getCenter(cell));
      await tester.pump();
      await g.up();
      await tester.pumpAndSettle();
      expect(find.byType(TetheredPanel), findsNothing);
      final input = tester.widget<TextField>(find.byKey(const ValueKey('composer.input')));
      expect(input.controller!.text, contains('🎉'));
    });
  });
}
