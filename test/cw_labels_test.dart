import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/features/clips/clip_timeline_screen.dart';
import 'package:rasq_client/features/clips/host_clips.dart';
import 'package:rasq_client/features/clips/virtual_index.dart';
import 'package:rasq_client/features/lists/topic_toc.dart';
import 'package:rasq_client/features/rai/rai_functions.dart';
import 'package:rasq_client/features/relational/relational_engine.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

final _refProvider = Provider<Ref>((ref) => ref);

/// CW の中身を、クリップの見出し・目次・話題の目次・RAi の読む行に出さない (D-654)。
void main() {
  final acc = fakeSession().account;
  const hidden = 'ヤスダ';
  const secret = '犯人は #ヤスダ';
  const notice = '【CW: ミステリー】';
  const cw = 'ミステリー';
  Post post(String id, String body, {String? cw, Post? quote}) => Post(
      id: id,
      account: acc,
      author: UserSummary(id: 'u$id', account: acc, displayName: '読者'),
      createdAt: DateTime(2026, 11, 22, 12, id.hashCode % 5),
      body: body,
      contentWarning: cw,
      quote: quote);
  List<IndexEntry> flat(List<IndexEntry> entries) => [for (final e in entries) ...[e, ...flat(e.children)]];
  ConversationEvent event(List<Post> posts) => ConversationEvent.root(posts.first)..posts.addAll(posts.skip(1));

  testWidgets('クリップの見出し・キーワード・目次', (tester) async {
    final clip = HostClip(id: 'c1', name: '読んだ本', createdAt: DateTime(2026, 11, 22), entries: [
      for (final p in [post('a', secret, cw: cw), post('b', secret, cw: cw)]) HostClipEntry(postKey: p.key, addedAt: p.createdAt, snapshot: postSnapshot(p)),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: [sessionStorageProvider.overrideWithValue(MemorySessionStorage({hostClipsStorageKey: jsonEncode([clip.toJson()])}))],
      child: MaterialApp(theme: RasqTheme.light(), home: ClipTimelineScreen(clip: clip.info)),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining(hidden, findRichText: true), findsNothing);
  });

  group('クリップの目次', () {
    for (final (name, posts) in <(String, List<Post>)>[
      ('CW どうし', [post('a', secret, cw: cw), post('b', secret, cw: cw)]),
      ('CW と、ふつうの 1 件', [post('a', secret, cw: cw), post('b', '#ヤスダ って誰')]),
      ('CW つきを引用した投稿どうし', [post('a', 'これ', quote: post('q', secret, cw: cw)), post('b', 'それ', quote: post('q', secret, cw: cw))]),
      ('2 階層目', [for (final id in ['a', 'b', 'c', 'd']) post(id, '#読書会'), post('e', '#読書会 $secret', cw: cw), post('f', '#読書会 $secret', cw: cw)]),
    ]) {
      test('章の名前に出さない: $name', () {
        expect([for (final e in flat(buildClipIndex(posts))) e.label], everyElement(isNot(contains(hidden))));
      });
    }

    test('章の分け方は、CW が無いときと同じ', () {
      List<Post> make(String? cw) => [post('a', secret, cw: cw), post('b', secret, cw: cw), post('c', '天気')];
      List<String> shape(List<IndexEntry> i) => [for (final e in flat(i)) e.postKeys.join(',')];
      expect(shape(buildClipIndex(make(cw))), shape(buildClipIndex(make(null))));
    });

    test('ふつうの投稿 2 件に共通する語は、CW が混ざっても名前にする', () {
      expect(buildClipIndex([post('a', '#読書会'), post('b', '#読書会'), post('c', '#読書会', cw: cw)]).first.label, '#読書会');
    });
  });

  test('リストの話題の名前に出さない', () {
    for (final posts in [
      [post('a', secret, cw: cw), post('b', secret, cw: cw)],
      [post('a', secret, cw: cw), post('b', '#ヤスダ って誰')],
    ]) {
      final e = indexFromConversationEvents([event(posts)]).single;
      expect(e.label, isNot(contains(hidden)));
      expect(e.postKeys, [for (final p in posts) p.key]);
    }
  });

  for (final body in [secret, '']) {
    testWidgets('話題の目次の代表投稿は注意書きだけ(本文${body.isEmpty ? '無し' : 'あり'})', (tester) async {
      final p = post('a', body, cw: cw);
      await tester.pumpWidget(ProviderScope(
        child: MaterialApp(
          theme: RasqTheme.light(),
          home: Scaffold(
            body: ListTopicsTab(
              scope: 'list:x',
              postsTabIndex: 0,
              posts: {p.key: p},
              entries: [IndexEntry(id: 'x', label: '関連投稿', labelSource: 'fallback', postKeys: [p.key], startedAt: p.createdAt, lastActiveAt: p.createdAt)],
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.textContaining(hidden, findRichText: true), findsNothing);
      expect(find.textContaining(notice, findRichText: true), findsOneWidget);
    });
  }

  testWidgets('RAi の読む行(TL・1 件・スレッド・開いている画面・通知)', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(MemorySessionStorage({SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': acc.key})})),
        pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: (_) => [post('p1', secret, cw: cw), post('p2', '読んだ')]))),
      ],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
    final c = ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
    final runner = RaiFunctionRunner(c.read(_refProvider));
    Future<void> check(String fn, [Map<String, String> args = const {}]) async {
      final r = await runner.run(RaiFunctionCall(name: fn, args: args));
      expect(r.text, isNot(contains(hidden)), reason: '$fn $args');
      expect(r.text, contains(notice), reason: '$fn $args');
    }

    await check('timeline.list');
    await check('posts.fetch');
    await check('post.get', {'id': 'p1'});
    await check('post.thread', {'post': 'p1'});
    await check('page.read');
    c.read(routerProvider).go(Routes.notifications);
    await tester.pumpAndSettle();
    await check('page.read');
  });
}
