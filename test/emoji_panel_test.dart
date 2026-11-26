import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/compose/compose_providers.dart';
import 'package:rasq_client/features/compose/emoji_panel.dart';
import 'package:rasq_client/session/session_providers.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

void main() {
  testWidgets('ピッカー: サーバー絵文字はジャンル毎に省略表示、∨ で展開 (D-043)', (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final emojis = [
      for (var i = 0; i < 20; i++) EmojiInfo(name: 'a$i', url: Uri.parse('https://e/a$i.webp'), category: 'ジャンルA'),
      for (var i = 0; i < 3; i++) EmojiInfo(name: 'b$i', url: Uri.parse('https://e/b$i.webp'), category: 'ジャンルB'),
      EmojiInfo(name: 'c0', url: Uri.parse('https://e/c0.webp')),
    ];
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(MemorySessionStorage()),
        customEmojisProvider.overrideWith((ref) async => emojis),
      ],
      child: MaterialApp(theme: RasqTheme.light(), home: Scaffold(body: EmojiPanel(onPick: (_) {}, height: 1100))),
    ));
    await tester.pumpAndSettle();

    // セクション見出しとジャンル行(カテゴリ無しは「その他」)。
    expect(find.text('デフォルト'), findsOneWidget);
    expect(find.text('サーバー'), findsOneWidget);
    expect(find.textContaining('ジャンルA'), findsOneWidget);
    expect(find.textContaining('ジャンルB'), findsOneWidget);
    expect(find.textContaining('その他'), findsOneWidget);
    expect(find.text('20'), findsOneWidget); // ジャンルA の件数

    // 折りたたみ時は先頭 collapsedCount(12)件だけ → 展開で増える。
    final genreA = find.textContaining('ジャンルA');
    final before = tester.widgetList(find.byType(RasqCustomEmoji)).length;
    await tester.tap(genreA);
    await tester.pumpAndSettle();
    final after = tester.widgetList(find.byType(RasqCustomEmoji)).length;
    expect(after, greaterThan(before));

    // もう一度タップで折りたたみに戻る。
    await tester.tap(genreA);
    await tester.pumpAndSettle();
    expect(tester.widgetList(find.byType(RasqCustomEmoji)).length, before);
  });

  testWidgets('アクションバー系クローム (D-053/D-055 の第2系統): バーが上辺・掴んで離すと逆付き', (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final spec = FowSpec(initialHeightFactor: 0.5);
    const barKey = Key('attached-bar');
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(MemorySessionStorage()),
        customEmojisProvider.overrideWith((ref) async => const <EmojiInfo>[]),
      ],
      child: MaterialApp(
        theme: RasqTheme.light(),
        home: Scaffold(body: EmojiPanel(onPick: (_) {}, height: 400, actionBar: const SizedBox(key: barKey, height: 40, width: double.infinity), spec: spec)),
      ),
    ));
    await tester.pumpAndSettle();

    final bar = find.byKey(barKey);
    final search = find.byType(RasqSearchBar);
    // 既定は「下方向へつく」= バーが上辺、ハンドルは反対側(下)。
    expect(tester.getTopLeft(bar).dy, lessThan(tester.getTopLeft(search).dy));
    expect(find.byWidgetPredicate((w) => w is Semantics && w.properties.label == 'サイズ変更ハンドル'), findsOneWidget);

    // バー(ヘッダー枠)を掴んで下へドラッグ → 離した位置で逆付きに決定。
    await tester.drag(bar, const Offset(0, 150));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(bar).dy, greaterThan(tester.getTopLeft(search).dy));
  });

  testWidgets('履歴 / 予測には、このアカウントのサーバーにあるカスタム絵文字だけを出す (D-282)', (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final emojis = [EmojiInfo(name: 'here', url: Uri.parse('https://e/here.webp'), category: 'A')];
    late ProviderContainer c;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(MemorySessionStorage()),
        customEmojisProvider.overrideWith((ref) async => emojis),
      ],
      child: MaterialApp(
        theme: RasqTheme.light(),
        home: Scaffold(body: Consumer(builder: (context, ref, _) {
          c = ProviderScope.containerOf(context);
          // 付いているリアクション: 他サーバーの絵文字(名前だけ借りてくる)。このサーバーに無いものは、予測に出さない。
          return EmojiPanel(onPick: (_) {}, height: 1100, existingReactions: const {':elsewhere@other.example:': 9, ':here@.:': 2});
        })),
      ),
    ));
    await tester.pumpAndSettle();
    // 別のアカウントで使った絵文字(このサーバーには無い)と、あるもの、Unicode を履歴へ。
    c.read(recentEmojiProvider.notifier)
      ..push(':elsewhere:')
      ..push(':here:')
      ..push('🎉');
    await tester.pumpAndSettle();
    Finder cell(String e) => find.byWidgetPredicate((w) => w is RasqCustomEmoji && w.fallbackText == e);
    expect(cell(':elsewhere:'), findsNothing);
    expect(cell(':here:'), findsWidgets);
    expect(cell('🎉'), findsWidgets);
  });

  testWidgets('中で下へ引っ張ると、サーバーの絵文字を全部読み直す (2026-11-26)', (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    var loads = 0;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(MemorySessionStorage()),
        customEmojisProvider.overrideWith((ref) async {
          loads++;
          return [EmojiInfo(name: 'v$loads', url: Uri.parse('https://e/v$loads.webp'), category: 'ジャンル')];
        }),
      ],
      child: MaterialApp(theme: RasqTheme.light(), home: Scaffold(body: EmojiPanel(onPick: (_) {}, height: 1100))),
    ));
    await tester.pumpAndSettle();
    expect(loads, 1);
    await tester.fling(find.byKey(const ValueKey('emoji.list')), const Offset(0, 600), 1500);
    await tester.pumpAndSettle();
    expect(loads, 2, reason: '読み直した');
  });
}
