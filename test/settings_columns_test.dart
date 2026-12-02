import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/features/settings/settings_dsl.dart' show SettingsDslScreen, settingsAreaProvider;
import 'package:rasq_client/features/settings/settings_screen.dart';
import 'package:rasq_client/shell/column_layout.dart';
import 'package:rasq_client/features/settings/settings_section_screen.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

// 幅の広い画面では通常ページと同じ幅の配分で、設定一覧を残したまま詳細を辿る。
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

  Finder inPane(Finder f) => find.descendant(of: find.byKey(const ValueKey('settings.detail')), matching: f);

  testWidgets('通常カラムの幅を使い、設定一覧を作り直さず右で進んで戻る', (tester) async {
    final container = await pump(tester, const Size(2400, 1600));
    final menu = find.byKey(const ValueKey('settings.listPane'));
    final details = find.byKey(const ValueKey('settings.detail'));
    final originalMenu = tester.element(find.byType(SettingsScreen));
    final split = splitColumns(1200, ColumnLayout.standard);
    expect(tester.getSize(menu).width, split.large);
    expect(tester.getSize(details).width, split.small);
    expect(tester.widget<SettingsSectionScreen>(inPane(find.byType(SettingsSectionScreen))).sectionId, 'about');

    await tester.tap(find.text('アプリの外観').first);
    await tester.pumpAndSettle();
    expect(tester.widget<SettingsSectionScreen>(inPane(find.byType(SettingsSectionScreen))).sectionId, 'appearance');
    expect(tester.element(find.byType(SettingsScreen)), same(originalMenu));
    expect(tester.getSize(menu).width, split.small);
    expect(tester.getSize(details).width, split.large);

    await container.read(settingsAreaProvider(columnLayoutArea).notifier).set('split', ColumnSplit.even.name);
    await tester.pumpAndSettle();
    expect(tester.getSize(menu).width, 600);
    expect(tester.getSize(details).width, 600);
    expect(inPane(find.byIcon(Icons.arrow_back_ios_new)), findsOneWidget);
    expect(find.byIcon(Icons.menu), findsOneWidget);

    await tester.tap(inPane(find.text('第3カラム')).first);
    await tester.pumpAndSettle();
    expect(inPane(find.byType(SettingsDslScreen)), findsOneWidget);
    await tester.drag(menu, const Offset(150, 0));
    await tester.pumpAndSettle();
    expect(inPane(find.byType(SettingsDslScreen)), findsOneWidget);
    await tester.drag(details, const Offset(150, 0));
    await tester.pumpAndSettle();
    expect(inPane(find.byType(SettingsDslScreen)), findsNothing);
    expect(tester.element(find.byType(SettingsScreen)), same(originalMenu));

    await tester.tap(inPane(find.byKey(const ValueKey('settings.appearance.theme'))));
    await tester.pumpAndSettle();
    expect(details, findsOneWidget);
    expect(inPane(find.byType(SettingsSectionScreen)), findsNothing);

    tester.view.physicalSize = const Size(800, 1600);
    await tester.pumpAndSettle();
    expect(details, findsNothing);
    expect(find.byKey(const ValueKey('settings.appearance.theme')), findsNothing);
    container.read(routerProvider).pop();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('settings.appearance.theme')), findsOneWidget);
  });

  testWidgets('狭い画面は今までどおり 1 つのカラム', (tester) async {
    await pump(tester, const Size(800, 1600));
    expect(find.byKey(const ValueKey('settings.columns')), findsNothing);
    expect(find.byKey(const ValueKey('settings.detail')), findsNothing);
  });
}
