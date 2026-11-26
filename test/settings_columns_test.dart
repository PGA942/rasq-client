import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/features/settings/settings_dsl.dart' show SettingsDslScreen;
import 'package:rasq_client/features/settings/settings_section_screen.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

// D-709: 幅の広い画面では設定を 2 つのカラムで。最初は「RASQについて」、節も設定のページも右側の中で進んで戻る。
void main() {
  Future<ProviderContainer> pump(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final storage = MemorySessionStorage({SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key})});
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(storage),
        pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: (_) => const []))),
      ],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
    final c = ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
    c.read(routerProvider).push(Routes.settings);
    await tester.pumpAndSettle();
    return c;
  }

  Finder inPane(Finder f) => find.descendant(of: find.byType(SettingsDetailPane), matching: f);

  testWidgets('幅の広い画面: 右に「RASQについて」、節を押すと右が替わり、設定のページは右の中で開いて戻る', (tester) async {
    await pump(tester, const Size(2400, 1600));
    expect(find.byKey(const ValueKey('settings.columns')), findsOneWidget);
    expect(tester.widget<SettingsSectionScreen>(inPane(find.byType(SettingsSectionScreen))).sectionId, 'about');
    await tester.tap(find.text('アプリの外観').first);
    await tester.pumpAndSettle();
    expect(tester.widget<SettingsSectionScreen>(inPane(find.byType(SettingsSectionScreen))).sectionId, 'appearance');
    // 右側のいちばん上の画面には戻るを出さない。
    expect(inPane(find.byIcon(Icons.arrow_back_ios_new)), findsNothing);
    await tester.tap(inPane(find.text('第3カラム')).first);
    await tester.pumpAndSettle();
    expect(inPane(find.byType(SettingsDslScreen)), findsOneWidget);
    await tester.tap(inPane(find.byIcon(Icons.arrow_back_ios_new)).last);
    await tester.pumpAndSettle();
    expect(inPane(find.byType(SettingsDslScreen)), findsNothing);
    expect(find.byKey(const ValueKey('settings.columns')), findsOneWidget, reason: '設定は閉じない');
  });

  testWidgets('狭い画面は今までどおり 1 つのカラム', (tester) async {
    await pump(tester, const Size(800, 1600));
    expect(find.byKey(const ValueKey('settings.columns')), findsNothing);
    expect(find.byType(SettingsDetailPane), findsNothing);
  });
}
