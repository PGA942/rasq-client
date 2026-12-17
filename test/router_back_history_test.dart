import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_client/shell/headers.dart';
import 'package:rasq_client/shell/window_controls.dart';
import 'package:is_app_windowed/is_app_windowed.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

/// D-966: 設定などのルーターで積んだページでも、< の長押しで履歴(戻れるページの見出し)を出す。
/// D-965: AppBar の < も、iPad の窓の 🚥 を避けて右へ。
void main() {
  setUp(debugClearPageTitles);
  tearDown(() => RasqWindowControls.debugIsIos = null);

  Future<ProviderContainer> pump(WidgetTester tester) async {
    final storage = MemorySessionStorage({SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key})});
    final registry = PluginRegistry()..register(FakeSnsPlugin(posts: (_) => const []));
    await tester.pumpWidget(ProviderScope(overrides: [sessionStorageProvider.overrideWithValue(storage), pluginRegistryProvider.overrideWithValue(registry)], child: const RasqApp()));
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
  }

  testWidgets('設定 → テーマ → テーマのミュート: < の長押しで、戻れるページ(近い順)を出し、選ぶとそこまで戻る', (tester) async {
    final c = await pump(tester);
    final router = c.read(routerProvider);
    router.push(Routes.settings);
    await tester.pumpAndSettle();
    router.push('${Routes.settings}/theme');
    await tester.pumpAndSettle();
    router.push('${Routes.settings}/theme-muted');
    await tester.pumpAndSettle();
    final chain = routerBackChain(router.routerDelegate.currentConfiguration);
    expect(chain.map((e) => e.pops), [1, 2], reason: 'テーマ → 設定(見出しの無いタブの先頭は出さない)');
    final titles = [for (final e in chain) e.title];

    final back = find.byTooltip('戻る').last;
    await tester.longPress(back);
    await tester.pumpAndSettle();
    expect(find.text(titles[1]), findsWidgets);
    await tester.tap(find.descendant(of: find.byType(OverlayHost), matching: find.text(titles[1])).last);
    await tester.pumpAndSettle();
    expect(routerBackChain(router.routerDelegate.currentConfiguration), isEmpty, reason: '設定の先頭まで戻った');
    expect(find.text(titles[1]), findsWidgets);
  });

  testWidgets('AppBar の < は窓のときだけ 🚥 の幅ぶん右へ', (tester) async {
    RasqWindowControls.debugIsIos = true;
    Widget app(bool windowed) => MaterialApp(
          home: IsAppWindowed(
            isWindowed: windowed,
            child: Builder(
              builder: (context) => Scaffold(
                appBar: AppBar(leadingWidth: windowAwareLeadingWidth(context), leading: AvoidWindowControls(child: IconButton(key: const ValueKey('back'), icon: const Icon(Icons.arrow_back), onPressed: () {}))),
              ),
            ),
          ),
        );
    await tester.pumpWidget(app(false));
    await tester.pumpAndSettle();
    final x0 = tester.getTopLeft(find.byKey(const ValueKey('back'))).dx;
    await tester.pumpWidget(app(true));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byKey(const ValueKey('back'))).dx, greaterThanOrEqualTo(RasqWindowControls.width));
    expect(x0, lessThan(RasqWindowControls.width));
  });

  testWidgets('D-970: leading を書いていない AppBar の自動の < も、窓のときだけ 🚥 を避ける', (tester) async {
    RasqWindowControls.debugIsIos = true;
    // アプリと同じく、窓かどうかはナビゲーターより上で配る(押したページからも見える)。
    Widget app(bool windowed) => MaterialApp(
          builder: (context, child) => IsAppWindowed(isWindowed: windowed, child: child!),
          home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (context) => Scaffold(appBar: AppBar(leadingWidth: windowAwareLeadingWidth(context), leading: windowAwareImpliedLeading(context), title: const Text('子'))),
                    )),
                    child: const Text('開く'),
                  ),
                ),
              ),
            ),
        );
    for (final windowed in [false, true]) {
      await tester.pumpWidget(const SizedBox()); // 前の積みを捨てる
      await tester.pumpWidget(app(windowed));
      await tester.tap(find.text('開く'));
      await tester.pumpAndSettle();
      final x = tester.getTopLeft(find.byType(BackButton)).dx;
      if (windowed) {
        expect(x, greaterThanOrEqualTo(RasqWindowControls.width));
      } else {
        expect(x, lessThan(RasqWindowControls.width), reason: '窓でなければいつもどおり');
      }
    }
  });
}
