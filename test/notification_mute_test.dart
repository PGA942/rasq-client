import 'dart:convert';

import 'package:flutter/material.dart' hide Page;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/features/notifications/notification_mute.dart';
import 'package:rasq_client/features/onboarding/sns_discover_screen.dart';
import 'package:rasq_client/features/post/post_detail_screen.dart';
import 'package:rasq_client/features/settings/blocked_words.dart';
import 'package:rasq_client/features/settings/mute_block_screen.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

/// 通知のミュート(人と言葉、D-725)と、文字を選んだときのメニュー(単語ミュート・単語通知ミュート・検索の中身)。
void main() {
  const me = AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'me');
  const alice = UserSummary(id: 'alice', account: AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'alice'), displayName: 'アリス');
  const bob = UserSummary(id: 'bob', account: AccountId(kind: SnsKind.misskey, instance: 'other.test', handle: 'Bob'), displayName: 'ボブ');
  Post post(String body) => Post(id: 'p', account: me, author: alice, createdAt: DateTime(2026, 11, 27), body: body);
  NotificationItem n(String id, List<UserSummary> actors, {NotificationKind kind = NotificationKind.reaction, Post? p, String? title}) =>
      NotificationItem(id: id, account: me, kind: kind, createdAt: DateTime(2026, 11, 27), actors: actors, post: p, title: title);

  group('当たり方', () {
    test('人: 全員がミュートなら外す(まとめた通知に、ほかの人がいれば残す)。サーバーまで見て、大文字小文字は見ない', () {
      final m = NotificationMute(users: {'bob@other.test'});
      expect(notificationMuteUserKey(bob), 'bob@other.test');
      final items = [n('a', [bob]), n('b', [bob, alice]), n('c', [alice]), n('d', const [], kind: NotificationKind.system, title: 'お知らせ')];
      expect([for (final x in m.filter(items)) x.id], ['b', 'c', 'd']);
      const otherBob = UserSummary(id: 'b2', account: AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'bob'), displayName: '別のボブ');
      expect(m.mutes(n('e', [otherBob])), isFalse, reason: 'ほかのサーバーの同じ名前は別の人');
    });

    test('言葉: 通知の投稿(リアクションされた自分の投稿も)と、システム通知の見出しで外す。書き方はブロックしたワードと同じ', () {
      final m = NotificationMute(words: ['ネタバレ', 'spoiler ending']);
      final items = [
        n('r', [alice], p: post('これはネタバレ')),
        n('m', [alice], kind: NotificationKind.mention, p: post('SPOILER: the Ending')),
        n('s', const [], kind: NotificationKind.system, title: 'ネタバレのお知らせ'),
        n('ok', [alice], kind: NotificationKind.reply, p: post('spoiler だけ')),
      ];
      expect([for (final x in m.filter(items)) x.id], ['ok']);
      expect(NotificationMute().filter(items), same(items), reason: '空なら同じ一覧');
    });

    test('読み書き: 人の切り替え・言葉は同じものを足さない・外す', () async {
      final c = ProviderContainer(overrides: [sessionStorageProvider.overrideWithValue(MemorySessionStorage())]);
      addTearDown(c.dispose);
      final a = c.read(notificationMuteActionsProvider);
      await a.setUser(bob, true);
      expect(await a.addWord('ネタバレ'), isTrue);
      expect(await a.addWord(' ネタバレ '), isFalse);
      expect(c.read(notificationMuteProvider).users, {'bob@other.test'});
      expect(c.read(notificationMuteProvider).words, ['ネタバレ']);
      await a.setUser(bob, false);
      await a.removeWord('ネタバレ');
      expect(c.read(notificationMuteProvider).isEmpty, isTrue);
    });
  });

  group('アプリで', () {
    final body = find.text('ロケットの打ち上げを見に行った');

    Future<ProviderContainer> pump(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          sessionStorageProvider.overrideWithValue(MemorySessionStorage({
            SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key}),
          })),
          pluginRegistryProvider.overrideWithValue(PluginRegistry()
            ..register(FakeSnsPlugin(posts: (v) => [Post(id: 'p1', account: v, author: alice, createdAt: DateTime(2026, 11, 18, 10), body: 'ロケットの打ち上げを見に行った')]))),
        ],
        child: const RasqApp(),
      ));
      await tester.pumpAndSettle();
      return ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
    }

    testWidgets('通知の「…」: この人の通知をミュート → 一覧から消え、「元に戻す」で戻る。「管理」から通知のミュートの一覧へ', (tester) async {
      final c = await pump(tester);
      c.read(routerProvider).go(Routes.notifications);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('notif.more.n1')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('notif.more.n1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('アリス の通知をミュート'));
      await tester.pumpAndSettle();
      expect(c.read(notificationMuteProvider).users, {'alice@example.test'});
      expect(find.byKey(const ValueKey('notif.more.n1')), findsNothing, reason: 'アリスの通知は一覧から消える');
      expect(find.text('アリス の通知をミュートしました'), findsOneWidget);
      await tester.tap(find.text('元に戻す'));
      await tester.pumpAndSettle();
      expect(c.read(notificationMuteProvider).users, isEmpty);
      expect(find.byKey(const ValueKey('notif.more.n1')), findsOneWidget);

      // 「管理」→ ミュートのタブの「通知のミュート」。
      await tester.tap(find.byKey(const ValueKey('notif.more.n1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('通知のミュートを管理'));
      await tester.pumpAndSettle();
      expect(find.byType(MuteBlockScreen), findsOneWidget);
      expect(find.byType(NotificationMuteView), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('notifMute.input')), 'ネタバレ');
      await tester.tap(find.byKey(const ValueKey('notifMute.add')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('notifMute.word.ネタバレ')), findsOneWidget);
      expect(c.read(notificationMuteProvider).words, ['ネタバレ']);
    });

    Future<void> openSelection(WidgetTester tester) async {
      await tester.tap(body);
      await tester.pumpAndSettle();
      expect(find.byType(PostDetailScreen), findsOneWidget);
      final selectable = find.descendant(of: find.byType(PostDetailScreen), matching: find.byKey(const ValueKey('post.body.selectable')));
      await tester.longPress(find.descendant(of: selectable, matching: body));
      await tester.pumpAndSettle();
      expect(find.byType(AdaptiveTextSelectionToolbar), findsOneWidget);
    }

    /// 選択の道具が狭いと、後ろの項目は「…」の先に入る。
    Future<void> tapToolbarItem(WidgetTester tester, String label) async {
      final bar = find.byType(AdaptiveTextSelectionToolbar);
      final item = find.descendant(of: bar, matching: find.text(label));
      if (item.evaluate().isEmpty) {
        await tester.tap(find.descendant(of: bar, matching: find.byType(IconButton)).last);
        await tester.pumpAndSettle();
      }
      await tester.tap(item);
      await tester.pumpAndSettle();
    }

    testWidgets('選んだ文字: 単語通知ミュート → 通知のミュートに、単語ミュート → ブロックしたワードに', (tester) async {
      final c = await pump(tester);
      await openSelection(tester);
      await tapToolbarItem(tester, '単語通知ミュート');
      final w = c.read(notificationMuteProvider).words;
      expect(w, hasLength(1));
      expect('ロケットの打ち上げを見に行った'.contains(w.single), isTrue);
      expect(find.text('「${w.single}」を通知でミュートしました'), findsOneWidget);
      expect(c.read(blockedWordsProvider), isEmpty, reason: 'ブロックしたワードとは別');

      await openSelection(tester);
      await tapToolbarItem(tester, '単語ミュート');
      expect(c.read(blockedWordsProvider), hasLength(1));
    });

    testWidgets('選んだ文字の「検索」: 検索のタイムライン / SNSサービスを探す(投稿・画像から・人から・RAiに聞く)', (tester) async {
      await pump(tester);
      await openSelection(tester);
      await tapToolbarItem(tester, '検索');
      for (final l in ['検索のタイムライン', 'SNSサービスを探す: 投稿・画像から', 'SNSサービスを探す: 人から', 'SNSサービスを探す: RAiに聞く']) {
        expect(find.text(l), findsOneWidget, reason: l);
      }
      await tester.tap(find.text('SNSサービスを探す: RAiに聞く'));
      await tester.pumpAndSettle();
      expect(find.byType(DiscoverAskScreen), findsOneWidget);
      final ask = tester.widget<DiscoverAskScreen>(find.byType(DiscoverAskScreen));
      expect(ask.initialText, isNotEmpty, reason: '選んだ文字を入れる(送るのは自分で)');
    });
  });
}
