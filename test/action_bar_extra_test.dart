import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/features/home/action_bar_config.dart';
import 'package:rasq_client/features/home/post_row.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

/// D-906: 増設アクションバー。並べたボタンだけを、投稿のヘッダーの … の左に詰めて出す(既定は空)。
void main() {
  const acc = AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'tester');
  Post post(String id) => Post(id: id, account: acc, author: UserSummary(id: 'u-$id', account: acc, displayName: '誰か'), createdAt: DateTime(2026, 9, 1), body: '本文');

  test('並べたものだけ出る', () {
    const actions = [
      ActionDescriptor(id: 'reply', genreTag: 'Reply', label: '返信', icon: 'reply'),
      ActionDescriptor(id: 'renote', genreTag: 'Repost', label: 'リノート', icon: 'repeat'),
    ];
    expect(const ActionBarConfig().applyPlacedOnly(actions), isEmpty);
    final e = const ActionBarConfig(order: ['renote']).applyPlacedOnly(actions);
    expect([for (final x in e) (x as SingleActionEntry).action.id], ['renote']);
    expect(ActionBarConfigStore.defaultFor(ActionBarConfigStore.extraKey(acc.key)).hidden, isEmpty);
  });

  Future<ProviderContainer> pump(WidgetTester tester, Map<String, String> saved, {PostExtraBarMode mode = PostExtraBarMode.header}) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final storage = MemorySessionStorage({
      SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key}),
      ...saved,
    });
    final registry = PluginRegistry()..register(FakeSnsPlugin(posts: (_) => [post('m1')]));
    late ProviderContainer c;
    await tester.pumpWidget(ProviderScope(
      overrides: [sessionStorageProvider.overrideWithValue(storage), pluginRegistryProvider.overrideWithValue(registry)],
      child: Consumer(builder: (context, ref, _) {
        c = ProviderScope.containerOf(context);
        final actions = ref.watch(currentSnsSessionProvider)?.actions ?? const <ActionDescriptor>[];
        return MaterialApp(home: Scaffold(body: ListView(children: [PostRow(post: post('m1'), actions: actions, onAction: (_, {args = const {}}) async {}, extraBar: mode)])));
      }),
    ));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    return c;
  }

  testWidgets('既定では出ない', (tester) async {
    await pump(tester, const {});
    expect(find.byKey(ValueKey('post.extraBar.${post('m1').key}')), findsNothing);
  });

  testWidgets('並べるとヘッダーに出て、本来のバーにも残る', (tester) async {
    await pump(tester, {'${ActionBarConfigStore.storageKey}.${ActionBarConfigStore.extraKey(acc.key)}': jsonEncode(const ActionBarConfig(order: ['renote']).toJson())});
    final bar = find.byKey(ValueKey('post.extraBar.${post('m1').key}'));
    expect(bar, findsOneWidget);
    expect(find.descendant(of: bar, matching: find.byTooltip('リノート')), findsOneWidget);
    expect(find.descendant(of: bar, matching: find.byTooltip('返信')), findsNothing);
    expect(find.byTooltip('リノート'), findsNWidgets(2), reason: '下のバーにもある');
  });

  testWidgets('スレッドのページの開いた投稿では出さない(ページのヘッダーに出す)', (tester) async {
    await pump(tester, {'${ActionBarConfigStore.storageKey}.${ActionBarConfigStore.extraKey(acc.key)}': jsonEncode(const ActionBarConfig(order: ['renote']).toJson())}, mode: PostExtraBarMode.hidden);
    expect(find.byKey(ValueKey('post.extraBar.${post('m1').key}')), findsNothing);
  });
}
