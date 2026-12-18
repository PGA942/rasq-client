import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/features/compose/composer_sheet.dart' show composerFowId;
import 'package:rasq_client/features/dm/dm_room_screen.dart';
import 'package:rasq_client/features/dm/dm_threads.dart' show dmTopicTags;
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

/// D-926: 人の DM へ移るときのひと区切り(流れの一覧)・+ / ↓ の FAB・流れの画面。
void main() {
  const v = AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'tester');
  const alice = UserSummary(id: 'alice', account: AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'alice'), displayName: 'アリス');
  const me = UserSummary(id: 'me', account: v, displayName: 'わたし');
  Post m(String id, UserSummary who, int min, String body, {String? replyTo}) =>
      Post(id: id, account: v, author: who, createdAt: DateTime(2026, 12, 14, 10, min), body: body, replyToId: replyTo);
  // 流れ A = アリスが始めた 3 通、流れ B = 自分が始めた 2 通(新しいのは B)。
  final dm = [
    m('b1', alice, 30, 'Bへの返事 ロケット見たい', replyTo: 'b'),
    m('b', me, 20, 'わたしが始めた話 #うに ロケットの打ち上げ'),
    m('a2', alice, 12, 'Aのさいご', replyTo: 'a1'),
    m('a1', me, 11, 'Aのへんじ', replyTo: 'a'),
    m('a', alice, 10, 'アリスが始めた話'),
  ];

  Future<ProviderContainer> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(MemorySessionStorage({
          SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key}),
        })),
        pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: (a) => [m('p1', alice, 0, 'ふつうの投稿')], dmPosts: (_) => dm))),
      ],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
  }

  testWidgets('人の DM はまず流れの一覧: 相手・新着の数・流れごとの行(自分が始めた流れも)。常駐のコンポーザーは置かない', (tester) async {
    final c = await pump(tester);
    c.read(routerProvider).push(Routes.dmRoom('alice'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('dm.threads')), findsOneWidget);
    expect(find.byKey(const ValueKey('dm.threads.peer')), findsOneWidget);
    expect(find.text('新着: 2件'), findsOneWidget);
    final a = dm.last;
    final b = dm[1];
    expect(find.byKey(ValueKey('dm.threads.row.${a.key}')), findsOneWidget);
    expect(find.byKey(ValueKey('dm.threads.row.${b.key}')), findsOneWidget);
    expect(find.textContaining('わたしが始めた話'), findsOneWidget, reason: '自分が始めた流れも並ぶ');
    // 角丸の › の枠の中に、その流れの 1〜3 通 (D-958)。大元が中にあれば見出しは繰り返さない。
    final rowA = find.byKey(ValueKey('dm.threads.row.${a.key}'));
    for (final p in [dm[4], dm[3], dm[2]]) {
      expect(find.descendant(of: rowA, matching: find.byKey(ValueKey('dm.threads.msg.${p.key}'))), findsOneWidget);
    }
    expect(find.descendant(of: rowA, matching: find.byKey(const ValueKey('dm.threads.head'))), findsNothing);
    expect(find.descendant(of: rowA, matching: find.byIcon(Icons.chevron_right)), findsOneWidget);
    // 話題の語(関連TLと同じ特徴語): ハッシュタグが先、2 通以上に出る語。
    expect(find.byKey(const ValueKey('dm.threads.peer.server')), findsOneWidget, reason: '相手のサーバーのアイコン');
    expect(find.byKey(const ValueKey('dm.threads.tag.うに')), findsOneWidget);
    expect(find.byKey(const ValueKey('dm.threads.tag.ロケット')), findsOneWidget);
    // 新しい流れが上。
    expect(tester.getTopLeft(find.byKey(ValueKey('dm.threads.row.${b.key}'))).dy, lessThan(tester.getTopLeft(find.byKey(ValueKey('dm.threads.row.${a.key}'))).dy));
    expect(c.read(overlayManagerProvider).contains(composerFowId), isFalse);
    expect(find.byKey(const ValueKey('dm.fab.newThread')), findsOneWidget);
    expect(find.byKey(const ValueKey('dm.fab.latest')), findsOneWidget);
  });

  testWidgets('行を押すとその流れだけ。送るとその流れへの返信(常駐のコンポーザー)。↓ は いちばん新しい流れを開く', (tester) async {
    final c = await pump(tester);
    c.read(routerProvider).push(Routes.dmRoom('alice'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('dm.threads.row.${dm.last.key}')));
    await tester.pumpAndSettle();
    final room = find.byType(DmRoomScreen).last;
    expect(find.descendant(of: room, matching: find.byKey(ValueKey('dm.row.${dm[2].key}'))), findsOneWidget);
    expect(find.descendant(of: room, matching: find.byKey(ValueKey('dm.row.${dm[0].key}'))), findsNothing, reason: 'ほかの流れは出さない');
    expect(c.read(overlayManagerProvider).contains(composerFowId), isTrue);

    c.read(routerProvider).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('dm.fab.latest')));
    await tester.pumpAndSettle();
    final latest = find.byType(DmRoomScreen).last;
    expect(find.descendant(of: latest, matching: find.byKey(ValueKey('dm.row.${dm[0].key}'))), findsOneWidget);
  });

  testWidgets('D-976: 返信でない 1 通だけの流れでも、流れの画面のコンポーザーは最後の 1 通への返信(新しい流れにしない)', (tester) async {
    final loose = m('c', alice, 40, 'ぽつんと 1 通');
    dm.insert(0, loose);
    addTearDown(() => dm.remove(loose));
    final registry = PluginRegistry()..register(FakeSnsPlugin(posts: (a) => [m('p1', alice, 0, 'ふつうの投稿')], dmPosts: (_) => dm));
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(MemorySessionStorage({
          SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key}),
        })),
        pluginRegistryProvider.overrideWithValue(registry),
      ],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
    final c = ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
    c.read(routerProvider).push(Routes.dmRoom('alice'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('dm.threads.row.${loose.key}')));
    await tester.pumpAndSettle();
    expect(c.read(overlayManagerProvider).contains(composerFowId), isTrue);
    await tester.enterText(find.byType(TextField).last, 'つづき');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '返信').last);
    await tester.pumpAndSettle();
    final s = registry.session(fakeSession()) as FakeSnsSession;
    expect(s.lastDm, isNull, reason: 'ふつうの DM(新しい流れ)にしない');
    expect(s.lastDraft?.replyToId, 'c');
  });

  testWidgets('一覧の右上から、ぜんぶの流れを並べる表示へ', (tester) async {
    final c = await pump(tester);
    c.read(routerProvider).push(Routes.dmRoom('alice'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('dm.threads.all')));
    await tester.pumpAndSettle();
    final room = find.byType(DmRoomScreen).last;
    expect(find.descendant(of: room, matching: find.byKey(const ValueKey('dm.messages'))), findsOneWidget);
    expect(find.descendant(of: room, matching: find.byKey(const ValueKey('dm.threads'))), findsNothing);
  });

  test('話題の語: ハッシュタグが先、2 通以上の語、URL・数字・メンション・参加者は除く', () {
    final posts = [
      m('1', alice, 1, '@tester ロケット https://x.example/a 2026 アリス'),
      m('2', me, 2, 'ロケット #うに 2026 @alice'),
      m('3', alice, 3, '種子島でロケット 種子島 tester'),
      m('4', me, 4, '種子島 みたい'),
    ];
    expect(dmTopicTags(posts), ['うに', 'ロケット', '種子島']);
  });
}
