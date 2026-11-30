import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/features/compose/composer_sheet.dart';
import 'package:rasq_client/features/settings/settings_dsl.dart';
import 'package:rasq_client/mock/mock_data.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

// D-779: コンポーザーのツールバーの道具を並び替える(保存した順に出す、元の並びに戻せる)。
void main() {
  test('並びの決め方: 知らないもの・重なりは捨て、足りないものは既定の順で後ろに', () {
    expect(composerToolOrder(null), composerToolIds);
    expect(composerToolOrder(['emoji', 'nope', 'camera', 'emoji']).take(3), ['emoji', 'camera', 'image']);
    expect(composerToolOrder(['emoji']).toSet(), composerToolIds.toSet());
  });

  testWidgets('保存した順にツールバーを並べ、並び替えの FOW の「元の並びに戻す」で戻る', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final storage = MemorySessionStorage({
      SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key}),
      '$composerPrefsArea.v1': jsonEncode({'toolOrder': ['emoji', 'camera']}),
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(storage),
        pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: MockData.timeline))),
      ],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
    await openHomeComposer(tester);
    await tester.pumpAndSettle();
    double x(String key) => tester.getCenter(find.byKey(ValueKey(key))).dx;
    expect(x('composer.tool.emoji'), lessThan(x('composer.tool.camera')), reason: '絵文字が先');
    expect(x('composer.tool.camera'), lessThan(x('composer.tool.image')));

    await tester.ensureVisible(find.byKey(const ValueKey('composer.tool.reorder')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('composer.tool.reorder')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('composer.toolReorder.list')), findsOneWidget);
    expect(tester.getCenter(find.byKey(const ValueKey('composer.toolReorder.emoji'))).dy, lessThan(tester.getCenter(find.byKey(const ValueKey('composer.toolReorder.camera'))).dy));
    await tester.tap(find.byKey(const ValueKey('composer.toolReorder.reset')));
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.byKey(const ValueKey('composer.toolReorder.camera'))).dy, lessThan(tester.getCenter(find.byKey(const ValueKey('composer.toolReorder.emoji'))).dy), reason: '元の並び');
    final c = ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
    expect(c.read(settingsAreaProvider(composerPrefsArea)).value?['toolOrder'], isNull);
  });
}
