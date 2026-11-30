import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/features/compose/composer_tool_order.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';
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

  testWidgets('保存した順にツールバーを並べる(並び替えのボタンはツールバーに出さない)', (tester) async {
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
    expect(find.byKey(const ValueKey('composer.tool.reorder')), findsNothing, reason: 'D-780: 並び替えは投稿先のカスタマイズで');

  });

  testWidgets('投稿先のカスタマイズの並び替え (D-780): つまんで動かすと保存、「元の並びに戻す」で消す', (tester) async {
    final storage = MemorySessionStorage({'$composerPrefsArea.v1': jsonEncode({'toolOrder': ['emoji']})});
    await tester.pumpWidget(ProviderScope(
      overrides: [sessionStorageProvider.overrideWithValue(storage)],
      child: MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: SingleChildScrollView(child: ComposerToolOrderEditor())),
      ),
    ));
    await tester.pumpAndSettle();
    double y(String id) => tester.getCenter(find.byKey(ValueKey('composer.toolReorder.$id'))).dy;
    expect(y('emoji'), lessThan(y('camera')));
    // カメラを 1 つ上(絵文字の上)へ。
    final handle = find.descendant(of: find.byKey(const ValueKey('composer.toolReorder.camera')), matching: find.byIcon(Icons.drag_handle));
    final g = await tester.startGesture(tester.getCenter(handle));
    await tester.pump();
    final dy = -(y('camera') - y('emoji')) - 8;
    for (var k = 0; k < 10; k++) {
      await g.moveBy(Offset(0, dy / 10));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await tester.pumpAndSettle();
    final c = ProviderScope.containerOf(tester.element(find.byType(ComposerToolOrderEditor)));
    expect((c.read(settingsAreaProvider(composerPrefsArea)).value?['toolOrder'] as List).first, 'camera');
    await tester.tap(find.byKey(const ValueKey('composer.toolReorder.reset')));
    await tester.pumpAndSettle();
    expect(c.read(settingsAreaProvider(composerPrefsArea)).value?['toolOrder'], isNull);
    expect(y('camera'), lessThan(y('emoji')), reason: '元の並び');
  });
}
