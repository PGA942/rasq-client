import 'dart:convert';

import 'package:flutter/material.dart' hide Page;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/features/clips/clip_providers.dart';
import 'package:rasq_client/features/collections/rasq_collections.dart' show withoutBlockedRasqCollections;
import 'package:rasq_client/backend/rasq_collections_api.dart';
import 'package:rasq_client/features/home/timeline_providers.dart';
import 'package:rasq_client/features/settings/blocked_collections.dart';
import 'package:rasq_client/features/settings/blocked_words.dart';
import 'package:rasq_client/features/settings/mute_block_screen.dart';
import 'package:rasq_client/features/settings/settings_dsl.dart' show settingsAreaProvider;
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';
import 'package:sns_misskey/sns_misskey.dart' show misskeyMutedWordsFromLines, misskeyMutedWordsToLines;

import 'support/fakes.dart';

/// ブロックしたワード (D-615) と、ブロックしたリスト / クリップ (D-616)。
void main() {
  const acc = AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'tester');
  final author = UserSummary(id: 'u1', account: acc, displayName: '誰か');
  Post post(String id, String body, {String? cw, Post? quote, Poll? poll}) =>
      Post(id: id, account: acc, author: author, createdAt: DateTime(2026, 11, 1), body: body, contentWarning: cw, quote: quote, poll: poll);

  group('当たり方', () {
    test('空白で区切ると全部を含むもの、/…/ は正規表現、大文字小文字は見ない。本文・CW・投票・引用', () {
      final m = BlockedWordMatcher(['ネタバレ', 'spoiler ending', r'/\d{4}-\d{4}/']);
      expect(m.blocks(post('a', 'これはネタバレです')), isTrue);
      expect(m.blocks(post('b', 'SPOILER about the Ending')), isTrue, reason: '両方の語・大文字小文字は見ない');
      expect(m.blocks(post('c', 'spoiler only')), isFalse, reason: '片方だけでは当たらない');
      expect(m.blocks(post('d', '電話 0120-1234')), isTrue, reason: '正規表現');
      expect(m.blocks(post('e', 'ふつう', cw: 'ネタバレ注意')), isTrue, reason: 'CW');
      expect(m.blocks(post('f', 'ふつう', quote: post('q', 'ネタバレ'))), isTrue, reason: '引用の本文');
      expect(m.blocks(post('g', 'ふつう', poll: const Poll(options: [PollOption(text: 'ネタバレ', votes: 0)])), ), isTrue, reason: '投票');
      expect([for (final p in m.filter([post('a', 'ネタバレ'), post('z', 'ふつう')])) p.id], ['z']);
      expect(BlockedWordMatcher(['/[/']).isEmpty, isTrue, reason: '読めない正規表現は使わない');
    });

    test('通知: 届いた投稿(メンション / 返信 / 引用 / リノート)が当たるものだけ外す。自分の投稿へのリアクションは残す', () {
      final m = BlockedWordMatcher(['ネタバレ']);
      NotificationItem n(String id, NotificationKind k, Post? p) => NotificationItem(id: id, account: acc, kind: k, createdAt: DateTime(2026, 11, 1), actors: [author], post: p);
      final items = [
        n('m', NotificationKind.mention, post('1', 'ネタバレ')),
        n('r', NotificationKind.reaction, post('2', 'ネタバレ')),
        n('f', NotificationKind.follow, null),
        n('ok', NotificationKind.reply, post('3', 'ふつう')),
      ];
      expect([for (final x in m.filterNotifications(items)) x.id], ['r', 'f', 'ok']);
    });

    test('Misskey の mutedWords との変換', () {
      expect(misskeyMutedWordsToLines([['a', 'b'], '/x+/i', [], ' ', ['c']]), ['a b', '/x+/i', 'c']);
      expect(misskeyMutedWordsFromLines(['a b', ' /x+/i ', '', 'c']), [['a', 'b'], '/x+/i', ['c']]);
    });
  });

  group('端末と SNS', () {
    const other = AccountId(kind: SnsKind.mastodon, instance: 'mstdn.test', handle: 'me');
    AccountSession sess(AccountId a, String plugin) => AccountSession(account: a, pluginId: plugin, token: 't', createdAt: DateTime(2026, 11, 1), displayName: a.handle);

    Future<(ProviderContainer, List<String>)> container({List<Post> posts = const []}) async {
      final remote = <String>['SNSにあった語'];
      final storage = MemorySessionStorage({
        SessionsNotifier.storageKey: jsonEncode({'sessions': [sess(acc, 'test.fake').toJson(), sess(other, 'test.masto').toJson()], 'current': acc.key}),
      });
      final c = ProviderContainer(overrides: [
        sessionStorageProvider.overrideWithValue(storage),
        pluginRegistryProvider.overrideWithValue(PluginRegistry()
          ..register(FakeSnsPlugin(posts: (_) => posts, mutedWords: remote))
          ..register(FakeSnsPlugin(posts: (_) => const [], kind: SnsKind.mastodon, id: 'test.masto'))),
      ]);
      addTearDown(c.dispose);
      await c.read(sessionsProvider.future);
      await c.read(settingsAreaProvider(blockedWordsArea).future);
      return (c, remote);
    }

    test('足す / 外すと、ミュートワードに対応した SNS のアカウントにも反映する。取り込みもできる', () async {
      final (c, remote) = await container();
      final words = c.read(blockedWordsActionsProvider);
      final r = await words.add('ネタバレ');
      expect(r!.synced, 1, reason: 'Misskey 役だけ(Mastodon 役は未対応なので数えない)');
      expect(r.failures, isEmpty);
      expect(c.read(blockedWordsProvider), ['ネタバレ']);
      expect(remote, ['SNSにあった語', 'ネタバレ']);
      await words.add('ネタバレ');
      expect(remote, ['SNSにあった語', 'ネタバレ'], reason: '同じ語は足さない');
      final imported = await words.importFromSns();
      expect(imported.added, 1);
      expect(c.read(blockedWordsProvider), ['ネタバレ', 'SNSにあった語']);
      await words.remove('ネタバレ');
      expect(remote, ['SNSにあった語']);
      expect(c.read(blockedWordsProvider), ['SNSにあった語']);
      // 「SNS にも反映」を切ると、端末だけ。
      await words.setSync(false);
      expect(await words.add('端末だけ'), isNull);
      expect(remote, ['SNSにあった語']);
    });

    test('タイムラインから当たる投稿を外し、語を足すと取り直す', () async {
      final (c, _) = await container(posts: [post('p1', 'ネタバレ注意の話'), post('p2', 'ふつうの話')]);
      Future<List<String>> ids() async => [for (final p in (await c.read(timelineProvider(TimelineKind.home).future)).posts) p.id];
      final sub = c.listen(timelineProvider(TimelineKind.home), (_, _) {});
      addTearDown(sub.close);
      expect(await ids(), containsAll(['p1', 'p2']));
      await c.read(blockedWordsActionsProvider).add('ネタバレ');
      expect(await ids(), isNot(contains('p1')));
      expect(await ids(), contains('p2'));
    });
  });

  group('ブロックしたリスト / クリップ (D-616)', () {
    test('ブロックしたクリップ / RASQ のコレクションは一覧に出さない。解除で戻る', () async {
      final storage = MemorySessionStorage({SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key})});
      final c = ProviderContainer(overrides: [
        sessionStorageProvider.overrideWithValue(storage),
        pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: (_) => const []))),
      ]);
      addTearDown(c.dispose);
      await c.read(sessionsProvider.future);
      await c.read(settingsAreaProvider(blockedCollectionsArea).future);
      final sub = c.listen(userClipsProvider('u1'), (_, _) {});
      addTearDown(sub.close);
      expect([for (final x in (await c.read(userClipsProvider('u1').future))!) x.id], ['c-pub', 'c-priv']);
      const entry = BlockedCollection(kind: BlockedCollectionKind.snsClip, id: 'c-pub', title: '公開クリップ', scope: 'example.test');
      await c.read(blockedCollectionsActionsProvider).block(entry);
      expect([for (final x in (await c.read(userClipsProvider('u1').future))!) x.id], ['c-priv']);
      // ほかのサーバーの同じ id は別物。
      expect(c.read(blockedCollectionKeysProvider).contains(blockedCollectionKey(BlockedCollectionKind.snsClip, 'c-pub', scope: 'other.test')), isFalse);
      await c.read(blockedCollectionsActionsProvider).unblock(entry.key);
      expect([for (final x in (await c.read(userClipsProvider('u1').future))!) x.id], ['c-pub', 'c-priv']);

      RasqCollection rc(String id, RasqCollectionKind k) => RasqCollection.fromJson({'id': id, 'kind': k.wire, 'name': id});
      final blocked = {blockedCollectionKey(BlockedCollectionKind.rasqList, 'L1')};
      expect([for (final x in withoutBlockedRasqCollections(blocked, [rc('L1', RasqCollectionKind.list), rc('L1', RasqCollectionKind.clip), rc('L2', RasqCollectionKind.list)])) '${x.kind.wire}:${x.id}'], ['clip:L1', 'list:L2']);
    });
  });

  group('ミュート/ブロックの画面', () {
    Future<ProviderContainer> pump(WidgetTester tester, Widget child) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      late ProviderContainer c;
      await tester.pumpWidget(ProviderScope(
        overrides: [sessionStorageProvider.overrideWithValue(MemorySessionStorage())],
        child: Consumer(builder: (context, ref, _) {
          c = ProviderScope.containerOf(context);
          return MaterialApp(
            theme: RasqTheme.light(),
            locale: const Locale('ja'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: child),
          );
        }),
      ));
      await tester.pumpAndSettle();
      return c;
    }

    testWidgets('ワード: 足す・一覧・外す', (tester) async {
      final c = await pump(tester, const BlockedWordsView());
      expect(find.text('ブロックしたワードはありません'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('blockedWords.input')), 'ネタバレ');
      await tester.tap(find.byKey(const ValueKey('blockedWords.add')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('blockedWords.row.ネタバレ')), findsOneWidget);
      expect(c.read(blockedWordsProvider), ['ネタバレ']);
      await tester.tap(find.byKey(const ValueKey('blockedWords.remove.ネタバレ')));
      await tester.pumpAndSettle();
      expect(c.read(blockedWordsProvider), isEmpty);
    });

    testWidgets('リスト / クリップ: 一覧と解除', (tester) async {
      final c = await pump(tester, const BlockedCollectionsView());
      await c.read(blockedCollectionsActionsProvider).block(const BlockedCollection(kind: BlockedCollectionKind.rasqList, id: 'L1', title: '迷惑なリスト'));
      await tester.pumpAndSettle();
      expect(find.text('迷惑なリスト'), findsOneWidget);
      expect(find.text('RASQ リスト'), findsOneWidget);
      await tester.tap(find.text('ブロックを解除'));
      await tester.pumpAndSettle();
      expect(c.read(blockedCollectionsProvider), isEmpty);
    });
  });
}
