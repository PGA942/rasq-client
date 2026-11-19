import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/features/search/search_filter.dart';
import 'package:rasq_client/features/search/search_filter_bar_view.dart';
import 'package:rasq_client/features/search/search_history.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_design/rasq_design.dart';

/// 検索の欄 (D-600 / D-601): ジャンルのチップ = 同時検索の履歴、絞り込み中に外を押すと有効な項目だけを欄の中に。
void main() {
  const trends = ['t1', 't2', 't3', 't4', 't5', 't6', 't7'];

  group('チップ = 同時検索の履歴 (D-600)', () {
    ProviderContainer container() {
      final c = ProviderContainer(overrides: [sessionStorageProvider.overrideWithValue(MemorySessionStorage())]);
      addTearDown(c.dispose);
      return c;
    }

    test('検索するまではトレンド。検索ごとに一番古い 1 個を置き換え、並びにある言葉は置き換えない', () {
      final c = container();
      final chips = c.read(searchChipsProvider.notifier);
      expect(chips.chipsFor(trends), trends.take(maxGenreChips).toList());

      chips.record('宇宙', trends);
      expect(chips.chipsFor(trends), ['宇宙', 't2', 't3', 't4', 't5', 't6']);
      chips.record('#映画', trends);
      expect(chips.chipsFor(trends), ['宇宙', '映画', 't3', 't4', 't5', 't6']);

      // 同じ言葉(大文字小文字・# は見ない)とトレンドに出ている言葉は置き換えない。
      chips.record('宇宙', trends);
      chips.record('T4', trends);
      expect(chips.chipsFor(trends), ['宇宙', '映画', 't3', 't4', 't5', 't6']);

      // 全部入れ替わったら、一番古い検索(宇宙)から。
      for (final w in ['a', 'b', 'c', 'd']) {
        chips.record(w, trends);
      }
      expect(chips.chipsFor(trends), ['宇宙', '映画', 'a', 'b', 'c', 'd']);
      chips.record('e', trends);
      expect(chips.chipsFor(trends), ['e', '映画', 'a', 'b', 'c', 'd']);
      // 並びを写したあとは、トレンドが変わっても並びのまま。
      expect(chips.chipsFor(const ['x']), ['e', '映画', 'a', 'b', 'c', 'd']);
    });

    test('トレンドが少なければ後ろに足す', () {
      final c = container();
      final chips = c.read(searchChipsProvider.notifier);
      chips.record('a', const ['t1']);
      expect(chips.chipsFor(const ['t1']), ['t1', 'a']);
    });

    test('メモリだけ: 作り直す(起動し直す)とトレンドに戻る', () {
      final c1 = container();
      c1.read(searchChipsProvider.notifier).record('宇宙', trends);
      expect(c1.read(searchChipsProvider.notifier).chipsFor(trends).first, '宇宙');
      final c2 = container();
      expect(c2.read(searchChipsProvider.notifier).chipsFor(trends), trends.take(maxGenreChips).toList());
    });

    test('最近の検索を消すとトレンドに戻る(最後の 1 件を外したときも)', () async {
      final c = container();
      final chips = c.read(searchChipsProvider.notifier);
      final history = c.read(searchHistoryProvider.notifier);
      await history.record('宇宙');
      chips.record('宇宙', trends);
      await history.clear();
      expect(c.read(searchHistoryProvider), isEmpty);
      expect(chips.chipsFor(trends), trends.take(maxGenreChips).toList());

      await history.record('映画');
      chips.record('映画', trends);
      await history.remove('映画');
      expect(chips.chipsFor(trends), trends.take(maxGenreChips).toList());
    });
  });

  group('絞り込み中に外を押す (D-601)', () {
    Future<ProviderContainer> pump(WidgetTester tester) async {
      await tester.pumpWidget(ProviderScope(
        overrides: [sessionStorageProvider.overrideWithValue(MemorySessionStorage())],
        child: MaterialApp(
          theme: RasqTheme.light(),
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Column(children: [
              const Padding(padding: EdgeInsets.all(8), child: SearchFilterBox(genreCandidates: ['宇宙', '映画'])),
              Expanded(child: Container(key: const ValueKey('outside'), color: Colors.transparent)),
            ]),
          ),
        ),
      ));
      return ProviderScope.containerOf(tester.element(find.byType(SearchFilterBox)));
    }

    bool expanded(WidgetTester tester) => tester.widget<RasqExpandableSearchBox>(find.byType(RasqExpandableSearchBox)).expanded;

    testWidgets('畳むと有効な項目(並び替え・期間・ジャンル)だけが欄の中に右詰めで残り、押すと開く', (tester) async {
      final c = await pump(tester);
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      expect(expanded(tester), isTrue);

      // 並び替え(新しい順)とジャンル(宇宙)を選ぶ。期間は「すべて」のまま。
      c.read(searchFilterProvider.notifier).set(const SearchFilterState(sort: SearchSort.newest, genres: {'宇宙'}));
      await tester.pumpAndSettle();
      expect(expanded(tester), isTrue, reason: '絞り込み中でも、フォーカスがあるあいだは開いたまま');
      expect(find.byKey(const ValueKey('search.filter.summary')), findsNothing);

      // 欄の中(言葉の行、D-608)を押しても畳まない。入力中なので、その言葉で絞り込む。
      await tester.enterText(find.byType(TextField), 'ロケット');
      await tester.tap(find.byKey(const ValueKey('search.word.映画')));
      await tester.pumpAndSettle();
      expect(expanded(tester), isTrue);
      expect(c.read(searchFilterProvider).genres, {'宇宙', '映画'});
      c.read(searchFilterProvider.notifier).set(const SearchFilterState(sort: SearchSort.newest, genres: {'宇宙'}));
      await tester.pumpAndSettle();

      // 外を押す → 畳んで、有効な項目だけ。
      await tester.tap(find.byKey(const ValueKey('outside')));
      await tester.pumpAndSettle();
      expect(expanded(tester), isFalse);
      final summary = find.byKey(const ValueKey('search.filter.summary'));
      expect(summary, findsOneWidget);
      expect(find.descendant(of: summary, matching: find.text('新しい順')), findsOneWidget);
      expect(find.descendant(of: summary, matching: find.text('#宇宙')), findsOneWidget);
      expect(find.descendant(of: summary, matching: find.text('期間')), findsNothing);
      expect(find.descendant(of: summary, matching: find.text('#映画')), findsNothing);
      // 右詰め: チップは入力欄の右半分に。
      final box = tester.getRect(find.byType(RasqExpandableSearchBox));
      expect(tester.getRect(summary).right, greaterThan(box.center.dx));
      expect(tester.getRect(summary).left, greaterThan(box.left + box.width * 0.4));

      // 押すと開く。
      await tester.tap(summary);
      await tester.pumpAndSettle();
      expect(expanded(tester), isTrue);
      expect(find.byKey(const ValueKey('search.filter.summary')), findsNothing);
    });

    testWidgets('絞り込んでいなければ、外を押しても今まで通り(∨ で開いたままにできる)', (tester) async {
      await pump(tester);
      await tester.tap(find.byIcon(Icons.keyboard_arrow_down).first);
      await tester.pumpAndSettle();
      expect(expanded(tester), isTrue);
      await tester.tap(find.byKey(const ValueKey('outside')));
      await tester.pumpAndSettle();
      expect(expanded(tester), isTrue);
      expect(find.byKey(const ValueKey('search.filter.summary')), findsNothing);
    });
  });
}
