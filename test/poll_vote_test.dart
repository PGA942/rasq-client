import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';
import 'package:rasq_store/rasq_store.dart';

import 'support/fakes.dart';

/// 投票 (D-645): 投稿の行から投票でき、期限と「投票せずに結果を見る」が出る。
void main() {
  const options = [PollOption(text: '猫派', votes: 3), PollOption(text: '犬派', votes: 1)];

  Future<FakeSnsPlugin> pump(WidgetTester tester, {Poll? poll, String? cw}) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final storage = MemorySessionStorage({
      SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key}),
    });
    final plugin = FakeSnsPlugin(
      posts: (v) => [
        Post(
          id: 'q1',
          account: v,
          author: UserSummary(id: 'u', account: v, displayName: '作者'),
          createdAt: DateTime.now(),
          body: 'どっち',
          contentWarning: cw,
          poll: poll ?? Poll(options: options, expiresAt: DateTime.now().add(const Duration(days: 2, hours: 1))),
        ),
      ],
    );
    await tester.pumpWidget(ProviderScope(
      overrides: [sessionStorageProvider.overrideWithValue(storage), pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(plugin))],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
    return plugin;
  }

  test('投票の答えは、取り直した投稿に票が載るまで・締め切られるまで重ねる', () {
    final now = DateTime(2026, 11, 22);
    const open = Poll(options: options);
    const local = Poll(options: options, votedIndices: {1});
    expect(effectivePoll(open, null, now: now), same(open));
    expect(effectivePoll(open, local, now: now), same(local));
    const fetched = Poll(options: options, votedIndices: {0});
    expect(effectivePoll(fetched, local, now: now), same(fetched));
    final closed = Poll(options: options, expiresAt: DateTime(2026, 11, 21));
    expect(effectivePoll(closed, local, now: now), same(closed));
  });

  testWidgets('選択肢を押すと投票し、結果に替わる', (tester) async {
    final plugin = await pump(tester);
    expect(find.textContaining('残り 2日'), findsOneWidget);
    await tester.tap(find.text('犬派'));
    await tester.pumpAndSettle();
    expect([for (final s in plugin.opened) ...s.votes], [('q1', '1')]);
    expect(find.text('60%'), findsOneWidget);
    expect(find.text('40%'), findsOneWidget);
    expect(find.text('投票せずに結果を見る'), findsNothing);
  });

  testWidgets('送っている間に続けて押しても 1 票', (tester) async {
    final plugin = await pump(tester);
    final gate = Completer<void>();
    for (final s in plugin.opened) {
      s.voteGate = gate.future;
    }
    await tester.tap(find.text('犬派'));
    await tester.pump();
    await tester.tap(find.text('猫派'));
    await tester.pump();
    gate.complete();
    await tester.pumpAndSettle();
    expect([for (final s in plugin.opened) ...s.votes], [('q1', '1')]);
  });

  testWidgets('投票せずに結果を見る: 票は送らない。戻れば投票できる', (tester) async {
    final plugin = await pump(tester);
    await tester.tap(find.text('投票せずに結果を見る'));
    await tester.pumpAndSettle();
    expect(find.text('75%'), findsOneWidget);
    expect([for (final s in plugin.opened) ...s.votes], isEmpty);
    await tester.tap(find.text('投票に戻る'));
    await tester.pumpAndSettle();
    expect(find.text('75%'), findsNothing);
    await tester.tap(find.text('猫派'));
    await tester.pumpAndSettle();
    expect([for (final s in plugin.opened) ...s.votes], [('q1', '0')]);
  });

  testWidgets('閲覧注意の中の投票も投票できる', (tester) async {
    final plugin = await pump(tester, cw: '注意');
    if (find.text('犬派').evaluate().isEmpty) {
      await tester.tap(find.text('もっと見る').first);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('犬派'));
    await tester.pumpAndSettle();
    expect([for (final s in plugin.opened) ...s.votes], [('q1', '1')]);
  });

  testWidgets('失敗したら知らせて、投票できるまま', (tester) async {
    final plugin = await pump(tester);
    for (final s in plugin.opened) {
      s.voteError = SnsApiException(ErrorCode.internalServerError);
    }
    await tester.tap(find.text('犬派'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('投票できませんでした'), findsOneWidget);
    expect(find.text('投票せずに結果を見る'), findsOneWidget);
  });

  testWidgets('投票の口の無い SNS は、そう知らせる', (tester) async {
    final plugin = await pump(tester);
    for (final s in plugin.opened) {
      s.voteError = UnsupportedError('vote');
    }
    await tester.tap(find.text('犬派'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('この SNS プラグインは投票に対応していません'), findsOneWidget);
  });
}
