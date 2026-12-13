import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/features/compose/compose_providers.dart' show customEmojisProvider;
import 'package:rasq_client/features/compose/emoji_presets.dart' show quickEmojisProvider;
import 'package:rasq_client/features/post/open_link.dart';
import 'package:rasq_client/features/web/content_menu.dart';
import 'package:rasq_client/features/web/tile_link.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

/// D-917: 本文の絵文字 / コード / リンクの長押しのメニュー。
void main() {
  group('長押しを拾う所', () {
    Future<List<Object>> pump(WidgetTester tester, List<RasqSpan> spans) async {
      final hits = <Object>[];
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: GestureDetector(
            onLongPress: () => hits.add('ancestor'),
            child: RasqMediaPolicyScope(
              // 絵文字の画像は読みに行かない(テストで通信しない)。
              policy: RasqMediaPolicy.localOnly,
              child: RasqContentMenuScope(
                onLongPress: (_, t, rect) => hits.add(t),
                child: RasqRichText(spans, style: const TextStyle(fontSize: 20)),
              ),
            ),
          ),
        ),
      ));
      return hits;
    }

    Offset at(WidgetTester tester, String text, int index) {
      final p = tester.renderObject<RenderParagraph>(find.byType(RichText).first);
      final whole = p.text.toPlainText();
      final i = whole.indexOf(text) + index;
      final box = p.getBoxesForSelection(TextSelection(baseOffset: i, extentOffset: i + (text.length == 2 && index == 0 ? 2 : 1))).first.toRect();
      return p.localToGlobal(box.center);
    }

    testWidgets('コード・リンク・Unicode の絵文字はメニュー、ふつうの文字は今まで通り祖先の長押し', (tester) async {
      final url = Uri.parse('https://example.test/a');
      final hits = await pump(tester, [
        const RasqTextSpan('abc '),
        const RasqTextSpan('code', code: true),
        const RasqTextSpan(' x😀y '),
        RasqLinkSpan('link', url: url, onTap: () {}),
      ]);
      await tester.longPressAt(at(tester, 'code', 1));
      await tester.longPressAt(at(tester, 'link', 1));
      await tester.longPressAt(at(tester, '😀', 0));
      await tester.longPressAt(at(tester, 'abc', 1));
      expect(hits, [const RasqCodeTarget('code'), RasqLinkTarget(url, text: 'link'), const RasqUnicodeEmojiTarget('😀'), 'ancestor']);
    });

    testWidgets('カスタム絵文字', (tester) async {
      final hits = await pump(tester, [const RasqTextSpan('a '), RasqEmojiSpan(shortcode: 'blob@remote.test', url: Uri.parse('https://remote.test/e.png'))]);
      await tester.longPress(find.byType(RasqCustomEmoji));
      expect(hits, [RasqEmojiTarget(shortcode: 'blob@remote.test', url: Uri.parse('https://remote.test/e.png'))]);
    });

    testWidgets('範囲の外では何も変わらない', (tester) async {
      var long = 0;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: GestureDetector(onLongPress: () => long++, child: const RasqRichText([RasqTextSpan('code', code: true)]))),
      ));
      await tester.longPress(find.byType(RichText).first);
      expect(long, 1);
    });
  });

  test('引用とコピーの文字', () {
    expect(contentMenuQuote(const RasqCodeTarget('a`b')), '`aˋb`');
    expect(contentMenuQuote(const RasqCodeTarget('a\nb')), '```\na\nb\n```');
    expect(contentMenuQuote(RasqLinkTarget(Uri.parse('https://x.test/p'), text: '記事')), '[記事](https://x.test/p)');
    expect(contentMenuQuote(RasqLinkTarget(Uri.parse('https://x.test/p'), text: 'x.test/p')), 'https://x.test/p');
    expect(contentMenuText(const RasqEmojiTarget(shortcode: 'blob@remote.test')), ':blob:');
  });

  group('メニュー', () {
    late List<String> shared;
    late List<String> clipboard;
    late OverlayManager manager;

    Future<ProviderContainer> pump(WidgetTester tester, RasqContentTarget target, {List<String> presets = const ['👍']}) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      shared = [];
      clipboard = [];
      manager = OverlayManager();
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') clipboard.add((call.arguments as Map)['text'] as String);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      late BuildContext ctx;
      await tester.pumpWidget(ProviderScope(
        overrides: [
          overlayManagerProvider.overrideWithValue(manager),
          sessionStorageProvider.overrideWithValue(MemorySessionStorage()),
          contentShareProvider.overrideWithValue((t) async => shared.add(t)),
          externalUrlLauncherProvider.overrideWithValue((_) async {}),
          usableSessionsProvider.overrideWithValue(const []),
          customEmojisProvider.overrideWith((ref) async => [EmojiInfo(name: 'blob', url: Uri.parse('https://home.test/blob.png'))]),
          quickEmojisProvider.overrideWithValue(presets),
        ],
        child: MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: OverlayHost(manager: manager, child: Scaffold(body: Builder(builder: (c) {
            ctx = c;
            return const SizedBox.expand();
          }))),
        ),
      ));
      final c = ProviderScope.containerOf(ctx);
      await c.read(customEmojisProvider.future);
      showContentMenu(ctx, target, const Rect.fromLTWH(10, 10, 20, 20));
      await tester.pumpAndSettle();
      return c;
    }

    testWidgets('Unicode の絵文字: 引用・コピー・既定に追加・詳細・共有(リンクの行き先は出さない)', (tester) async {
      await pump(tester, const RasqUnicodeEmojiTarget('😀'));
      for (final k in ['quote', 'copy', 'addPreset', 'emojiDetail', 'share']) {
        expect(find.byKey(ValueKey('contentMenu.$k')), findsOneWidget, reason: k);
      }
      expect(find.byKey(const ValueKey('tileLink.external')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('contentMenu.emojiDetail')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('contentMenu.emojiDetail.body')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('contentMenu.copy')));
      await tester.pumpAndSettle();
      expect(clipboard, ['😀']);
    });

    testWidgets('既定に入っている / このサーバーに無いカスタム絵文字は「既定に追加」を出さない', (tester) async {
      await pump(tester, const RasqUnicodeEmojiTarget('👍'));
      expect(find.byKey(const ValueKey('contentMenu.addPreset')), findsNothing);
      manager.closeAll();
      await pump(tester, RasqEmojiTarget(shortcode: 'other@remote.test', url: Uri.parse('https://remote.test/o.png')));
      expect(find.byKey(const ValueKey('contentMenu.addPreset')), findsNothing);
      manager.closeAll();
      await pump(tester, RasqEmojiTarget(shortcode: 'blob@remote.test', url: Uri.parse('https://remote.test/b.png')));
      expect(find.byKey(const ValueKey('contentMenu.addPreset')), findsOneWidget, reason: '同じ名前がこのサーバーにある');
    });

    testWidgets('コード: 絵文字の項目は出さない。共有で中身', (tester) async {
      await pump(tester, const RasqCodeTarget('npm i'));
      expect(find.byKey(const ValueKey('contentMenu.addPreset')), findsNothing);
      expect(find.byKey(const ValueKey('contentMenu.emojiDetail')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('contentMenu.share')));
      await tester.pumpAndSettle();
      expect(shared, ['npm i']);
    });

    testWidgets('リンク: リンクのタイルと同じ行き先 + 引用・コピー・共有', (tester) async {
      await pump(tester, RasqLinkTarget(Uri.parse('https://example.test/page'), text: '記事'));
      for (final k in ['contentMenu.quote', 'contentMenu.copy', 'tileLink.external', 'contentMenu.share']) {
        expect(find.byKey(ValueKey(k)), findsOneWidget, reason: k);
      }
      expect(find.byKey(const ValueKey('contentMenu.addPreset')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('contentMenu.copy')));
      await tester.pumpAndSettle();
      expect(clipboard, ['https://example.test/page']);
    });
  });

  test('TileLink は行き先の手段を持つか', () {
    expect(TileLink.preview(Uri.parse('https://example.test/@alice')).findsNative, isTrue);
    expect(TileLink.preview(Uri.parse('https://example.test/page')).findsNative, isFalse);
  });
}
