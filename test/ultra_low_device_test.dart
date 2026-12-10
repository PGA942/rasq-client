import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/settings/low_resource_mode.dart';
import 'package:rasq_client/features/settings/settings_dsl.dart';
import 'package:rasq_client/session/session_providers.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_client/app/providers.dart' show overlayManagerProvider;
import 'package:rasq_design/rasq_design.dart';

/// 電話 / タブレットのアプリの極低リソースモード (D-876)。
void main() {
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    setRasqUltraLowResourceOnDevice(false);
  });

  test('起動のときに保存を読む: iOS / Android だけ、保存が入なら入', () async {
    final on = MemorySessionStorage({'$lowResourceArea.v1': jsonEncode({ultraLowResourceKey: true})});
    final off = MemorySessionStorage({'$lowResourceArea.v1': jsonEncode({lowResourceKey: true})});
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(await readDeviceUltraLowResource(on), isTrue);
    expect(await readDeviceUltraLowResource(off), isFalse);
    expect(await readDeviceUltraLowResource(MemorySessionStorage()), isFalse);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(await readDeviceUltraLowResource(on), isTrue);
    // デスクトップのアプリでは選べない(保存があっても切)。
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    expect(await readDeviceUltraLowResource(on), isFalse);
  });

  test('決めた値がそのまま極低リソース版の印になる(低リソースモードも入る)', () {
    expect(rasqUltraLowResource, isFalse);
    setRasqUltraLowResourceOnDevice(true);
    expect(rasqUltraLowResource, isTrue);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(c.read(lowResourceModeProvider), isTrue);
  });

  Widget wrap(SessionStorage storage) => ProviderScope(
        overrides: [sessionStorageProvider.overrideWithValue(storage)],
        child: MaterialApp(theme: RasqTheme.light(), home: const SettingsDslScreen(area: lowResourceArea)),
      );

  testWidgets('スイッチは電話 / タブレットだけ。入れると保存して「次の起動から」と知らせる', (tester) async {
    final storage = MemorySessionStorage();
    // テストの既定の端末は Android なので、まずデスクトップにして見る。
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    await tester.pumpWidget(wrap(storage));
    await tester.pumpAndSettle();
    expect(find.text('極低リソースモード'), findsNothing);

    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(wrap(storage));
    await tester.pumpAndSettle();
    final ultra = find.descendant(of: find.widgetWithText(RasqSwitchListTile, '極低リソースモード'), matching: find.byType(Switch));
    expect(tester.widget<Switch>(ultra).value, isFalse);
    await tester.tap(ultra);
    await tester.pumpAndSettle();
    final saved = jsonDecode((await storage.read('$lowResourceArea.v1'))!) as Map;
    expect(saved[ultraLowResourceKey], isTrue);
    final manager = ProviderScope.containerOf(tester.element(find.byType(SettingsDslScreen))).read(overlayManagerProvider);
    expect(manager.contains('settings.ultraLow.restart'), isTrue);
    manager.close('settings.ultraLow.restart');
    await tester.pumpAndSettle();
    // 画面の印は起動のときに決めたまま(切り替えは次の起動から)。
    expect(rasqUltraLowResource, isFalse);
    debugDefaultTargetPlatformOverride = null;
  });
}
