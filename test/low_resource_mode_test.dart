import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/features/settings/low_resource_mode.dart';
import 'package:rasq_client/features/settings/settings_dsl.dart';
import 'package:rasq_client/mock/mock_data.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

/// 低リソースモード (D-827〜D-829)。
void main() {
  test('既定: Web でメモリーが 4 GiB 以下なら入。分からないブラウザ・端末のアプリは切', () {
    expect(lowResourceDefaultFor(web: true, memoryGiB: 2), isTrue);
    expect(lowResourceDefaultFor(web: true, memoryGiB: 4), isTrue);
    expect(lowResourceDefaultFor(web: true, memoryGiB: 8), isFalse);
    expect(lowResourceDefaultFor(web: true), isFalse);
    expect(lowResourceDefaultFor(web: false, memoryGiB: 2), isFalse);
    // D-859: iPhone / iPad の WebKit は deviceMemory を出さないが入れる。端末のアプリでは見ない。
    expect(lowResourceDefaultFor(web: true, appleTouch: true), isTrue);
    expect(lowResourceDefaultFor(web: true, memoryGiB: 8, appleTouch: true), isTrue);
    expect(lowResourceDefaultFor(web: false, appleTouch: true), isFalse);
  });

  Future<ProviderContainer> pump(WidgetTester tester, {required bool deviceDefault, bool? saved}) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final storage = MemorySessionStorage({
      SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key}),
      if (saved != null) '$lowResourceArea.v1': jsonEncode({lowResourceKey: saved}),
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(storage),
        pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: MockData.timeline))),
        lowResourceDeviceDefaultProvider.overrideWithValue(deviceDefault),
      ],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
    addTearDown(() => applyLowResourceImageCache(false));
    return ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
  }

  bool scopeOn(WidgetTester tester) => RasqLowResourceScope.of(tester.element(find.byType(Scaffold).first));
  bool motionOff(WidgetTester tester) => MediaQuery.disableAnimationsOf(tester.element(find.byType(Scaffold).first));

  testWidgets('端末の既定が入なら、保存が無くても入: 画像の包み・キャッシュの上限・モーションの抑制', (tester) async {
    final c = await pump(tester, deviceDefault: true);
    expect(c.read(lowResourceModeProvider), isTrue);
    expect(scopeOn(tester), isTrue);
    expect(motionOff(tester), isTrue);
    expect(PaintingBinding.instance.imageCache.maximumSizeBytes, lowResourceImageCacheBytes);
    expect(PaintingBinding.instance.imageCache.maximumSize, lowResourceImageCacheCount);
  });

  testWidgets('切り替えた値は端末の既定より強い', (tester) async {
    final c = await pump(tester, deviceDefault: true, saved: false);
    expect(c.read(lowResourceModeProvider), isFalse);
    expect(scopeOn(tester), isFalse);
    expect(motionOff(tester), isFalse);
    expect(PaintingBinding.instance.imageCache.maximumSizeBytes, 100 << 20);
  });

  testWidgets('端末のアプリ(既定は切)でも、設定で入れられる', (tester) async {
    final c = await pump(tester, deviceDefault: false, saved: true);
    expect(c.read(lowResourceModeProvider), isTrue);
    expect(scopeOn(tester), isTrue);
  });

  testWidgets('設定の画面(モーションの抑制): スイッチは端末の既定を出し、切ると保存されて戻る', (tester) async {
    final c = await pump(tester, deviceDefault: true);
    c.read(routerProvider).push('/settings/dsl/$lowResourceArea');
    await tester.pumpAndSettle();
    final tile = find.widgetWithText(RasqSwitchListTile, '低リソースモード');
    expect(tile, findsOneWidget);
    final sw = find.descendant(of: tile, matching: find.byType(Switch));
    expect(tester.widget<Switch>(sw).value, isTrue);
    await tester.tap(sw);
    await tester.pumpAndSettle();
    expect(c.read(settingsAreaProvider(lowResourceArea)).value?[lowResourceKey], isFalse);
    expect(c.read(lowResourceModeProvider), isFalse);
    expect(PaintingBinding.instance.imageCache.maximumSizeBytes, 100 << 20);
  });

  for (final low in [false, true]) {
    testWidgets('隠れた TL のタブ: ${low ? '低リソースモードは捨てる (D-828)' : 'ふだんは生かしておく'}', (tester) async {
      await pump(tester, deviceDefault: low);
      // いま出ている TL の箱(`tl.view.<id>`)。
      Iterable<Key> views({bool offstage = false}) => find
          .byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('tl.view.'), skipOffstage: !offstage)
          .evaluate()
          .map((e) => e.widget.key!);
      final shown = views().single;
      final tabs = tester.widget<TabBar>(find.byType(TabBar)).controller ?? DefaultTabController.of(tester.element(find.byType(TabBar)));
      final start = tabs.index;
      Future<void> open(int i) async {
        tabs.animateTo(i);
        await tester.pumpAndSettle();
      }

      await open(start == 0 ? 1 : 0);
      expect(views().single, isNot(shown));
      expect(find.byKey(shown, skipOffstage: false), low ? findsNothing : findsOneWidget);
      // 戻ると組み直す。
      await open(start);
      expect(views().single, shown);
    });
  }
}
