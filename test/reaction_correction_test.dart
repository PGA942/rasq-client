import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

/// リアクションの誤爆の修正 (D-898): 付け直したら、チップは**サーバーの今の状態**(付け直した後のリアクション)を出す。
/// 前は、投稿の `reactions` / `myReaction` が取得したときのままで、元のリアクションが自分のものとして残っていた。
void main() {
  final author = UserSummary(id: 'u1', account: const AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'hanako'), displayName: 'ハナコ');

  testWidgets('👍 を付けていた投稿で 🎉 のチップを押す → 👍 は 1 減り、🎉 が自分のものになる。外すと自分のものは無くなる', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final storage = MemorySessionStorage({
      SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key}),
    });
    final plugin = FakeSnsPlugin(
      localEmojis: const {},
      posts: (v) => [Post(id: 'n1', account: v, author: author, createdAt: DateTime.now(), body: 'こんにちは', reactions: const {'👍': 2, '🎉': 1}, myReaction: '👍')],
    );
    await tester.pumpWidget(ProviderScope(
      overrides: [sessionStorageProvider.overrideWithValue(storage), pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(plugin))],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
    RasqReactionChips chips() => tester.widget<RasqReactionChips>(find.byType(RasqReactionChips).first);
    expect(chips().myReaction, '👍');
    expect(chips().reactions, {'👍': 2, '🎉': 1});

    chips().onTap!('🎉');
    await tester.pumpAndSettle();
    expect([for (final s in plugin.opened) ...s.reactionsSent], ['🎉']);
    expect(chips().myReaction, '🎉', reason: '付け直した後のリアクション(元の 👍 ではない)');
    expect(chips().reactions, {'👍': 1, '🎉': 2});

    // 自分の 🎉 をもう一度押す = 外す。
    chips().onTap!('🎉');
    await tester.pumpAndSettle();
    expect(chips().myReaction, isNull);
    expect(chips().reactions, {'👍': 1, '🎉': 1});
  });
}
