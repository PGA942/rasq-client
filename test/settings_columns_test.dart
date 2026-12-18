import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/app_host.dart';
import 'package:rasq_client/app/navigation.dart' show visibleLocationOf;
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/features/demo/recording_demo.dart';
import 'package:rasq_client/features/settings/plugin_demo_screen.dart';
import 'package:rasq_client/features/settings/settings_dsl.dart' show SettingsDslScreen, settingsAreaProvider;
import 'package:rasq_client/features/settings/settings_screen.dart';
import 'package:rasq_client/shell/column_layout.dart';
import 'package:rasq_client/shell/nav.dart' show rasqNavRailWidth;
import 'package:rasq_client/features/settings/settings_section_screen.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_models/rasq_models.dart' show AccountId, SnsKind;
import 'package:rasq_plugin_api/rasq_plugin_api.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_design/rasq_design.dart' show RasqSearchIcon;

import 'support/fakes.dart';

// 幅の広い画面では通常ページと同じ幅の配分で、設定一覧を残したまま詳細を辿る。
void main() {
  Future<ProviderContainer> pump(WidgetTester tester, Size size, {
    AccountSession? otherSession,
    List<RasqAccountRecord> accounts = const [],
    List<String> pluginSettingsPages = const [],
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final primary = fakeSession();
    final storage = MemorySessionStorage({
      SessionsNotifier.storageKey: jsonEncode({'sessions': [primary.toJson(), ?otherSession?.toJson()], 'current': primary.account.key}),
      if (accounts.isNotEmpty)
        RasqAccountsNotifier.storageKey: jsonEncode({'accounts': accounts.map((a) => a.toJson()).toList(), 'current': accounts.first.id, 'onboardingDone': true}),
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(storage),
        pluginRegistryProvider.overrideWithValue(PluginRegistry()
          ..register(FakeSnsPlugin(posts: (_) => const [], settingsPages: pluginSettingsPages))
          ..register(FakeSnsPlugin(id: 'test.other', posts: (_) => const []))),
      ],
      child: const RasqAppHost(),
    ));
    await tester.pumpAndSettle();
    final c = ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
    c.read(routerProvider).push(Routes.settings);
    await tester.pumpAndSettle();
    return c;
  }

  Finder inPane(Finder f) => find.descendant(of: find.byKey(const ValueKey('settings.detail')), matching: f);
  Finder scene(String name) => find.byKey(ValueKey('snsPluginDemo.$name'));
  const sceneDuration = Duration(milliseconds: 1500);
  String pluginPage(String area, String title) => jsonEncode({
    'schema': 'rasq.settings-page/1',
    'area': area,
    'title': title,
    'source': 'remote',
    'defaults': {'enabled': true},
    'root': {
      't': 'SwitchListTile',
      'k': 'enabled',
      'p': {'title': 'サンプルスイッチ', 'value': r'$.settings.enabled'},
      'on': {'change': 'settings.set'},
    },
  });

  testWidgets('設定ヘッダーで RASQ アカウントを切り替えると対応する SNS プラグインだけに変わる', (tester) async {
    final primary = fakeSession();
    final other = AccountSession(
      account: const AccountId(kind: SnsKind.misskey, instance: 'another.test', handle: 'other'),
      pluginId: 'test.other',
      token: 'token',
      createdAt: primary.createdAt,
    );
    final container = await pump(tester, const Size(800, 1600), otherSession: other, accounts: [
      RasqAccountRecord(id: 'primary', kind: RasqAccountKind.local, displayName: '最初のバンドル', sessionKeys: [primary.account.key], createdAt: primary.createdAt),
      RasqAccountRecord(id: 'other', kind: RasqAccountKind.local, displayName: '別のバンドル', sessionKeys: [other.account.key], createdAt: primary.createdAt),
    ]);
    final firstPlugin = find.byKey(const ValueKey('settings.plugin.test.fake'));
    final secondPlugin = find.byKey(const ValueKey('settings.plugin.test.other'));
    expect(firstPlugin, findsOneWidget);
    expect(secondPlugin, findsNothing);

    await tester.tap(find.byKey(const ValueKey('settings.accountPicker')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('別のバンドル'));
    await tester.pumpAndSettle();
    expect(container.read(currentRasqAccountProvider)?.id, 'other');
    expect(firstPlugin, findsNothing);
    expect(secondPlugin, findsOneWidget);
    await tester.tap(secondPlugin);
    await tester.pumpAndSettle();
    expect(container.read(currentSnsSessionProvider)?.pluginId, 'test.other');
    expect(find.byType(SettingsSectionScreen), findsOneWidget);
  });

  testWidgets('レガシードロップダウンを切り替えると FOW 内の並びが変わり、設定が保存される', (tester) async {
    final container = await pump(tester, const Size(2400, 1600));
    await tester.tap(find.text('アプリの外観').first);
    await tester.pumpAndSettle();
    await tester.tap(inPane(find.text('インターフェースの表示')));
    await tester.pumpAndSettle();

    final toggle = inPane(find.byType(Switch));
    expect(tester.widget<Switch>(toggle).value, isFalse);
    final manager = container.read(overlayManagerProvider);
    const anchor = Rect.fromLTWH(900, 80, 32, 32);
    Future<void> expectMenu({required bool vertical}) async {
      manager.showDropdown<int>(
        id: 'test.layout',
        anchor: anchor,
        items: const [RasqDropdownItem('項目 A', 1, checked: true), RasqDropdownItem('項目 B', 2, enabled: false)],
      );
      await tester.pumpAndSettle();
      expect(find.byType(TetheredPanel), findsOneWidget);
      final a = tester.getRect(find.byKey(const ValueKey('dropdown.test.layout.0')));
      final b = tester.getRect(find.byKey(const ValueKey('dropdown.test.layout.1')));
      expect(b.top, vertical ? greaterThan(a.top) : equals(a.top));
      expect(manager.handleBack(), isTrue);
      await tester.pumpAndSettle();
      expect(find.byType(TetheredPanel), findsNothing);
    }

    await expectMenu(vertical: false);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(toggle).value, isTrue);
    await expectMenu(vertical: true);
    final storage = container.read(sessionStorageProvider);
    final saved = jsonDecode((await storage.read('appearance.display.v1'))!) as Map<String, Object?>;
    expect(saved['legacyDropdownMenus'], isTrue);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await expectMenu(vertical: false);
  });

  testWidgets('通常カラムの幅を使い、設定一覧を作り直さず右で進んで戻る', (tester) async {
    final container = await pump(tester, const Size(2400, 1600));
    final menu = find.byKey(const ValueKey('settings.listPane'));
    final details = find.byKey(const ValueKey('settings.detail'));
    final originalMenu = tester.element(find.byType(SettingsScreen));
    final rail = find.byKey(const ValueKey('shell.rail'));
    final split = splitColumns(1200 - rasqNavRailWidth, ColumnLayout.standard);
    expect(tester.getSize(menu).width, split.small);
    expect(tester.getSize(details).width, split.large);
    expect(tester.getRect(rail).right, tester.getRect(menu).left);
    expect(find.descendant(of: rail, matching: find.byType(RasqSearchIcon)), findsWidgets);
    expect(find.byIcon(Icons.menu), findsNothing);
    expect(tester.widget<SettingsSectionScreen>(inPane(find.byType(SettingsSectionScreen))).sectionId, 'about');

    await tester.tap(find.text('アプリの外観').first);
    await tester.pumpAndSettle();
    expect(tester.widget<SettingsSectionScreen>(inPane(find.byType(SettingsSectionScreen))).sectionId, 'appearance');
    expect(tester.element(find.byType(SettingsScreen)), same(originalMenu));
    expect(tester.getSize(menu).width, split.small);
    expect(tester.getSize(details).width, split.large);

    await container.read(settingsAreaProvider(columnLayoutArea).notifier).set('split', ColumnSplit.even.name);
    await tester.pumpAndSettle();
    final half = (1200 - rasqNavRailWidth) / 2;
    expect(tester.getSize(menu).width, half);
    expect(tester.getSize(details).width, half);
    expect(inPane(find.byIcon(Icons.arrow_back_ios_new)), findsOneWidget);
    expect(find.byIcon(Icons.menu), findsNothing);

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

  testWidgets('狭い画面では下の共通フッターからタブに切り替えられる', (tester) async {
    final container = await pump(tester, const Size(800, 1600));
    expect(find.byKey(const ValueKey('settings.columns')), findsNothing);
    expect(find.byIcon(Icons.menu), findsNothing);
    final footer = find.byKey(const ValueKey('shell.footer'));
    expect(tester.getRect(footer).bottom, 800);
    expect(find.descendant(of: footer, matching: find.byType(RasqSearchIcon)), findsWidgets);
    await tester.tap(find.descendant(of: footer, matching: find.byTooltip('通知')));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsNothing);
    expect(visibleLocationOf(container.read(routerProvider).routerDelegate.currentConfiguration), Routes.notifications);
  });

  testWidgets('自動遷移デモの入口は開発者モードが有効なときだけ出る', (tester) async {
    final container = await pump(tester, const Size(800, 1600));
    container.read(routerProvider).push('/settings/dsl/about.developer');
    await tester.pumpAndSettle();
    final demo = find.text('プラグインの自動遷移デモ');
    expect(demo, findsNothing);

    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(demo, findsOneWidget);
    await tester.tap(demo);
    await tester.pumpAndSettle();
    expect(find.byType(PluginDemoScreen), findsOneWidget);
  });

  testWidgets('SNSデモはログイン先を切り替えずに全プラグインの画面を巡回する', (tester) async {
    final container = await pump(tester, const Size(800, 1600), pluginSettingsPages: [
      pluginPage('extra', '追加の設定'),
      pluginPage('account', 'サンプル設定'),
    ]);
    final router = container.read(routerProvider);
    router.push('/settings/dsl/about.developer');
    await tester.pumpAndSettle();
    final demo = find.text('SNSプラグインの自動遷移デモ');
    expect(demo, findsNothing);
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    await tester.tap(demo);
    await tester.pumpAndSettle();
    final start = find.text('デモを開始');
    await tester.tap(start);
    await tester.pump();
    expect(scene('test.fake.root'), findsOneWidget);
    expect(scene('columns'), findsOneWidget);
    expect(scene('test.fake.index'), findsOneWidget);
    expect(find.text('追加の設定'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1499));
    expect(scene('test.fake.root'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1));
    expect(scene('test.fake.settings.account'), findsOneWidget);
    expect(scene('test.fake.index'), findsOneWidget);
    expect(find.text('サンプル設定'), findsOneWidget);
    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
    for (final page in ['test.fake.settings.extra', 'test.fake.timeline', 'test.fake.profile', 'test.other.root', 'test.other.timeline', 'test.other.profile']) {
      await tester.pump(sceneDuration);
      expect(scene(page), findsOneWidget);
    }
    await tester.pump(sceneDuration);
    expect(start, findsOneWidget);
    expect(container.read(currentAccountProvider), fakeSession().account);
  });

  testWidgets('SNS の権限を押すと説明 FOW が開く', (tester) async {
    final page = jsonEncode({
      'schema': 'rasq.settings-page/1',
      'area': 'security',
      'title': '権限',
      'root': {
        't': 'ValueListTile',
        'p': {'title': 'ノートの作成と削除', 'value': 'write:notes'},
      },
    });
    final c = await pump(tester, const Size(800, 1600), pluginSettingsPages: [page]);
    c.read(routerProvider).push('/settings/dsl/sns.security');
    await tester.pumpAndSettle();
    await tester.tap(find.text('ノートの作成と削除'));
    await tester.pumpAndSettle();
    expect(c.read(overlayManagerProvider).contains('settings.sns.permission'), isTrue);
    expect(find.textContaining('この権限でできること'), findsOneWidget);
  });

  for (final size in [const Size(800, 1600), const Size(2400, 1600)]) {
    testWidgets('SNS設定から録画デモを再生し、元の設定に戻る (${size.width})', (tester) async {
      final original = await pump(tester, size, pluginSettingsPages: [
        pluginPage('account', 'サンプル設定'),
      ]);
      final router = original.read(routerProvider);
      router.push('/settings/section/sns');
      await tester.pumpAndSettle();

      final entry = find.byKey(const ValueKey('settings.sns.diagnostics'));
      final play = find.byKey(const ValueKey('settings.sns.playDemo'));
      expect(entry, findsNothing);
      await original.read(settingsAreaProvider('about.developer').notifier).set('enabled', true);
      await tester.pumpAndSettle();
      await tester.ensureVisible(entry);
      await tester.tap(entry);
      await tester.pumpAndSettle();
      final logging = find.byKey(const ValueKey('settings.sns.diagnosticLogging'));
      final diagnostics = original.read(snsDiagnosticsProvider);
      await tester.tap(logging);
      await tester.pumpAndSettle();
      expect(diagnostics.enabled('test.fake'), isTrue);
      expect(diagnostics.enabled('test.other'), isFalse);
      diagnostics.record('test.fake', 'sns.timeline', 'ok', Duration.zero);
      await tester.pumpAndSettle();
      expect(find.text('ログを書き出す').hitTestable(), findsOneWidget);
      await tester.tap(play);
      await tester.pumpAndSettle();

      expect(find.byType(SettingsScreen), findsNothing);
      expect(play, findsNothing);
      final demo = ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
      expect(demo, isNot(same(original)));
      expect(demo.read(currentAccountProvider)?.handle, 'demo');
      expect(original.read(currentAccountProvider), fakeSession().account);
      final chip = find.byKey(demoProgressChipKey);
      expect(chip.hitTestable(), findsOneWidget);
      expect(find.text('設定へ戻る'), findsNothing);
      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(find.text('設定へ戻る'), findsOneWidget);

      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('アカウントを開く'), findsOneWidget);
      if (size.width == 800) {
        tester.view.viewInsets = const FakeViewPadding(bottom: 670);
        await tester.pumpAndSettle();
        expect(find.text('アカウントを開く'), findsOneWidget);
      }
      await tester.tap(find.text('設定へ戻る'));
      await tester.pumpAndSettle();

      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(play, findsOneWidget);
      expect(find.text('設定へ戻る'), findsNothing);
      expect(original.read(currentAccountProvider), fakeSession().account);
      expect(visibleLocationOf(router.routerDelegate.currentConfiguration), Routes.settingsSnsDiagnostics);
    });
  }
}
