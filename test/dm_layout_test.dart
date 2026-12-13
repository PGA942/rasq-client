import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/features/dm/dm_layout.dart';
import 'package:rasq_client/features/dm/dm_message_list.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

/// D-910: DM の Discord のような表示。
void main() {
  const acc = AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'tester');
  const me = UserSummary(id: 'me', account: acc, displayName: 'わたし');
  const peer = UserSummary(id: 'peer', account: acc, displayName: 'あいて');
  final t0 = DateTime(2026, 12, 13, 10);
  Post m(String id, UserSummary who, int sec, {String? replyTo, String body = '本文'}) =>
      Post(id: id, account: acc, author: who, createdAt: t0.add(Duration(seconds: sec)), body: body, visibility: 'specified', replyToId: replyTo);

  test('同じ人の 1 分以内は続き。人が変わる / 1 分を超える / 前より前への返信は続きにしない', () {
    expect(dmContinues(m('a', me, 0), m('b', me, 30)), isTrue);
    expect(dmContinues(m('a', me, 0), m('b', me, 61)), isFalse);
    expect(dmContinues(m('a', me, 0), m('b', peer, 10)), isFalse);
    expect(dmContinues(m('a', me, 0), m('b', me, 10, replyTo: 'a')), isTrue, reason: 'すぐ前への返信は流れの続き');
    expect(dmContinues(m('a', me, 0), m('b', me, 10, replyTo: 'z')), isFalse, reason: '返信には使わない');
    expect(dmContinues(null, m('b', me, 10)), isFalse);
  });

  test('Fediverse の DM は返信の根ごとに分け、最後が新しい流れが先', () {
    final posts = [m('a', me, 0), m('b', peer, 10, replyTo: 'a'), m('c', peer, 20), m('d', me, 30, replyTo: 'c'), m('e', me, 40, replyTo: 'b'), m('f', me, 50), m('g', peer, 5)];
    final bs = dmBranches(posts, split: true);
    // 返信でつながった流れごとに枠。返信の無い 1 通ずつ(g / f)は 1 本にまとめる。
    expect([for (final b in bs) [for (final p in b.messages) p.id]], [['g', 'f'], ['a', 'b', 'e'], ['c', 'd']]);
    expect(dmBranches(posts, split: false).single.messages.length, 7);
    expect(dmSplitsByBranch(SnsKind.misskey), isTrue);
    expect(dmSplitsByBranch(SnsKind.bluesky), isFalse);
  });

  Future<void> pump(WidgetTester tester, List<Post> posts, {bool newestBottom = false}) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final registry = PluginRegistry()..register(FakeSnsPlugin(posts: (_) => posts));
    await tester.pumpWidget(ProviderScope(
      overrides: [sessionStorageProvider.overrideWithValue(MemorySessionStorage({SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key})})), pluginRegistryProvider.overrideWithValue(registry)],
      child: Consumer(builder: (context, ref, _) {
        final actions = ref.watch(currentSnsSessionProvider)?.actions ?? const <ActionDescriptor>[];
        return MaterialApp(home: Scaffold(body: DmMessageList(posts: posts, actions: actions, newestBottom: newestBottom, onAction: (_, _, {args = const {}}) async {})));
      }),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('続きはアイコンと名前を省き、アイコンの場所に DM のバー。長押しでもともとのバー', (tester) async {
    final posts = [m('a', peer, 0, body: 'ひとつめ'), m('b', peer, 20, body: 'ふたつめ'), m('c', me, 40, body: 'へんじ')];
    await pump(tester, posts, newestBottom: true);
    // a は名前つき、b は a の続き(新しいのが下)。
    expect(find.text('あいて'), findsOneWidget);
    expect(find.descendant(of: find.byKey(ValueKey('dm.row.${posts[1].key}')), matching: find.byKey(const ValueKey('postTile.continued'))), findsOneWidget);
    expect(find.descendant(of: find.byKey(ValueKey('dm.row.${posts[0].key}')), matching: find.byKey(const ValueKey('postTile.continued'))), findsNothing);
    // DM のバーは … とリアクション。もともとのバー(返信など)は長押しまで出ない。
    expect(find.byKey(ValueKey('dm.more.${posts[0].key}')), findsOneWidget);
    expect(find.descendant(of: find.byKey(ValueKey('dm.bar.${posts[0].key}')), matching: find.byTooltip('リアクション')), findsOneWidget);
    expect(find.descendant(of: find.byKey(ValueKey('dm.row.${posts[0].key}')), matching: find.byTooltip('返信')), findsNothing);
    await tester.longPress(find.text('ひとつめ'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byKey(ValueKey('dm.row.${posts[0].key}')), matching: find.byTooltip('返信')), findsOneWidget);
  });

  testWidgets('新しいのが上のときは、まとまりのいちばん新しいメッセージに名前を出す', (tester) async {
    final posts = [m('a', peer, 0, body: 'ひとつめ'), m('b', peer, 20, body: 'ふたつめ')];
    await pump(tester, posts);
    expect(find.descendant(of: find.byKey(ValueKey('dm.row.${posts[0].key}')), matching: find.byKey(const ValueKey('postTile.continued'))), findsOneWidget);
    expect(tester.getTopLeft(find.text('ふたつめ')).dy, lessThan(tester.getTopLeft(find.text('ひとつめ')).dy));
  });
}
