import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/features/dm/dm_providers.dart';
import 'package:rasq_client/features/dm/dm_screen.dart';
import 'package:rasq_client/features/dm/dm_search.dart';
import 'package:rasq_client/features/search/search_filter.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_client/shell/header_collapse.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

/// DM のページ (D-610): ヘッダーをしまえる・検索欄で絞る(並び替え・期間は検索のページと同じチップ)。
void main() {
  const me = AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'me');
  final now = DateTime(2026, 11, 19, 12);
  DmRoom room(String id, String name, {String? body, Duration? ago}) => DmRoom(
        id: id,
        peer: UserSummary(id: 'u-$id', account: AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: id), displayName: name),
        lastPost: body == null ? null : Post(id: 'p-$id', account: me, author: const UserSummary(id: 'x', account: me, displayName: 'x'), createdAt: now.subtract(ago ?? Duration.zero), body: body),
      );
  final rooms = [
    room('hana', 'はな', body: 'ねこの写真', ago: const Duration(hours: 1)),
    room('taro', 'たろう', body: 'はなさんに聞いた', ago: const Duration(days: 3)),
    room('jiro', 'じろう', body: 'こんにちは', ago: const Duration(days: 40)),
    room('saburo', 'さぶろう'),
  ];
  List<String> ids(List<DmRoom> list) => [for (final r in list) r.id];

  group('filterDmRooms', () {
    test('名前 / @ハンドル / 最後のメッセージで絞る。関連順は名前に当たったルームが先', () {
      expect(ids(filterDmRooms(rooms, '', SearchFilterState.initial, now: now)), ['hana', 'taro', 'jiro', 'saburo']);
      expect(ids(filterDmRooms(rooms, 'はな', SearchFilterState.initial, now: now)), ['hana', 'taro']);
      expect(ids(filterDmRooms(rooms, 'JIRO', SearchFilterState.initial, now: now)), ['jiro'], reason: '大文字小文字は見ない(ハンドル)');
      expect(ids(filterDmRooms(rooms, 'ねこ', SearchFilterState.initial, now: now)), ['hana']);
    });

    test('新しい順 / 古い順(メッセージの無いルームは後ろ)・期間', () {
      expect(ids(filterDmRooms(rooms, '', const SearchFilterState(sort: SearchSort.oldest), now: now)), ['jiro', 'taro', 'hana', 'saburo']);
      expect(ids(filterDmRooms(rooms.reversed.toList(), '', const SearchFilterState(sort: SearchSort.newest), now: now)), ['hana', 'taro', 'jiro', 'saburo']);
      expect(ids(filterDmRooms(rooms, '', const SearchFilterState(period: SearchPeriod.week), now: now)), ['hana', 'taro']);
      expect(ids(filterDmRooms(rooms, '', const SearchFilterState(period: SearchPeriod.day), now: now)), ['hana']);
    });
  });

  group('DM の画面', () {
    Future<ProviderContainer> pump(WidgetTester tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final manager = OverlayManager();
      await tester.pumpWidget(ProviderScope(
        overrides: [
          sessionStorageProvider.overrideWithValue(MemorySessionStorage()),
          overlayManagerProvider.overrideWithValue(manager),
          dmRoomsProvider.overrideWith((ref) async => rooms),
        ],
        child: MaterialApp(
          theme: RasqTheme.light(),
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: OverlayHost(manager: manager, child: const DmScreen()),
        ),
      ));
      await tester.pumpAndSettle();
      return ProviderScope.containerOf(tester.element(find.byType(DmScreen)));
    }

    testWidgets('打つたびにルームを絞り、当たらなければ「見つかりませんでした」。並び替えは検索のページと同じチップ(リアクション順は無い)', (tester) async {
      final c = await pump(tester);
      expect(find.text('さぶろう'), findsOneWidget);
      await tester.enterText(find.descendant(of: find.byKey(const ValueKey('dm.search')), matching: find.byType(TextField)), 'はな');
      await tester.pumpAndSettle();
      expect(find.text('はな'), findsWidgets);
      expect(find.text('たろう'), findsOneWidget, reason: 'メッセージに当たる');
      expect(find.text('さぶろう'), findsNothing);
      await tester.enterText(find.descendant(of: find.byKey(const ValueKey('dm.search')), matching: find.byType(TextField)), 'zzz');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('dm.search.empty')), findsOneWidget);

      // 並び替えのチップ → ドロップダウン(検索のページと同じ)。DM はリアクション順を出さない。
      await tester.tap(find.text('関連順'));
      await tester.pumpAndSettle();
      expect(find.text('新しい順'), findsOneWidget);
      expect(find.text('リアクション多い順'), findsNothing);
      await tester.tap(find.text('古い順'));
      await tester.pumpAndSettle();
      expect(c.read(dmFilterProvider).sort, SearchSort.oldest);
      expect(c.read(searchFilterProvider).sort, SearchSort.relevance, reason: '検索のページの状態とは別');
      expect(find.byKey(const ValueKey('search.settings')), findsNothing, reason: 'DM には検索の設定を出さない');
    });

    testWidgets('ヘッダーをしまう / 戻す', (tester) async {
      final c = await pump(tester);
      await tester.tap(find.byKey(const ValueKey('dm.header.collapse')));
      await tester.pumpAndSettle();
      expect(c.read(headerCollapsedProvider(dmHeaderArea)), isTrue);
      expect(find.byType(RasqTabs), findsNothing);
      expect(find.byKey(const ValueKey('dm.search')), findsOneWidget, reason: '検索欄は残す');
      expect(tester.getRect(find.byKey(const ValueKey('dm.search'))).left, greaterThan(tester.getRect(find.byKey(const ValueKey('dm.header.expand'))).right), reason: '浮かべたアイコンと重ならない');
      await tester.tap(find.byKey(const ValueKey('dm.header.expand')));
      await tester.pumpAndSettle();
      expect(find.byType(RasqTabs), findsOneWidget);
    });
  });
}
