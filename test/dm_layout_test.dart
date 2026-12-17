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
    // 返信でつながった流れごとに枠。返信の無い 1 通(g / f)もそれぞれ別の流れ (D-957: 別のスレッドを同じ枠に入れない)。
    expect([for (final b in bs) [for (final p in b.messages) p.id]], [['f'], ['a', 'b', 'e'], ['c', 'd'], ['g']]);
    expect(dmBranches(posts, split: false).single.messages.length, 7);
    expect(dmSplitsByBranch(SnsKind.misskey), isTrue);
    expect(dmSplitsByBranch(SnsKind.bluesky), isFalse);
  });

  test('大元のツリー (D-913): 途中を読み込んでいなくても、同じ根につながる返信は 1 つの枠に', () {
    final root = m('r', peer, -600, body: '大元');
    // x と y は、読み込んでいない投稿(r の下の z)への返信。根は r。
    final posts = [m('x', me, 0, replyTo: 'z'), m('y', peer, 10, replyTo: 'x'), m('w', peer, 20, replyTo: 'q'), m('v', me, 30, replyTo: 'w2')];
    final without = dmBranches(posts, split: true);
    expect([for (final b in without) [for (final p in b.messages) p.id]], [['v'], ['w'], ['x', 'y']], reason: '根が分からなければ x / y だけが 1 本、w / v は別々の流れ');
    final bs = dmBranches(posts, split: true, roots: {'x': root, 'w': root, 'v': root});
    final tile = bs.single;
    expect([for (final p in tile.messages) p.id], ['x', 'y', 'w', 'v']);
    expect(tile.root?.body, '大元');
    expect([for (final p in dmOrphanReplies(posts)) p.id], ['x', 'w', 'v']);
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
    // 同じ流れ(b は a への返信、c は b への返信)。返信でない 1 通は別の流れになる (D-957)。
    final posts = [m('a', peer, 0, body: 'ひとつめ'), m('b', peer, 20, body: 'ふたつめ', replyTo: 'a'), m('c', me, 40, body: 'へんじ', replyTo: 'b')];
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

  testWidgets('長い枠は新しいほうの 3 件だけ、「前の n 件」で開く (D-913)', (tester) async {
    // いちばん長い流れ(c、7 通)は開いた時点でたたまない (D-926)。それより短い長い流れ(a、6 通)はたたむ。
    final posts = [
      m('a', peer, 0, body: 'いち'),
      for (var i = 1; i < 6; i++) m('b$i', i.isEven ? peer : me, i * 120, replyTo: i == 1 ? 'a' : 'b${i - 1}', body: 'ば$i'),
      m('c', me, 1000, body: 'ながい'),
      for (var i = 1; i < 7; i++) m('c$i', i.isEven ? me : peer, 1000 + i * 120, replyTo: i == 1 ? 'c' : 'c${i - 1}', body: 'ち$i'),
      m('solo', me, 3000, body: 'ひとり'),
    ];
    await pump(tester, posts, newestBottom: true);
    final longest = posts.firstWhere((p) => p.id == 'c');
    expect(find.byKey(ValueKey('dm.branch.more.${longest.key}')), findsNothing, reason: 'いちばん長い流れはたたまない');
    expect(find.byKey(ValueKey('dm.row.${longest.key}')), findsOneWidget);
    await tester.ensureVisible(find.byKey(ValueKey('dm.branch.more.${posts.first.key}'), skipOffstage: false));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('dm.row.${posts.first.key}')), findsNothing);
    expect(find.text('いち'), findsOneWidget, reason: '枠の見出しは大元');
    expect(find.text('ば5'), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('dm.branch.more.${posts.first.key}')));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('dm.branch.more.${posts.first.key}'), skipOffstage: false), findsNothing);
    expect(find.byKey(ValueKey('dm.row.${posts.first.key}'), skipOffstage: false), findsOneWidget);
  });

  testWidgets('新しいのが上のときは、まとまりのいちばん新しいメッセージに名前を出す', (tester) async {
    final posts = [m('a', peer, 0, body: 'ひとつめ'), m('b', peer, 20, body: 'ふたつめ', replyTo: 'a')];
    await pump(tester, posts);
    expect(find.descendant(of: find.byKey(ValueKey('dm.row.${posts[0].key}')), matching: find.byKey(const ValueKey('postTile.continued'))), findsOneWidget);
    expect(tester.getTopLeft(find.text('ふたつめ')).dy, lessThan(tester.getTopLeft(find.text('ひとつめ')).dy));
  });
}
