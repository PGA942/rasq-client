import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pro_image_editor/pro_image_editor.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/features/plugins/media_plugin_panel.dart';
import 'package:rasq_client/features/plugins/pro_media_editor_screen.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

// D-783: 通常の編集のレイヤーの FOW: 押すといちばん前に、もう一度で戻る。目で隠して(書き出しから外す)、見せると元の位置へ。
void main() {
  final png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAIAAAABCAYAAAD0In+KAAAADklEQVR4nGP4z8AAQv8BD/kD/YURmXYAAAAASUVORK5CYII=');

  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('前に出す / 戻す・隠す / 見せる', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final storage = MemorySessionStorage({SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key})});
    await tester.pumpWidget(ProviderScope(overrides: [sessionStorageProvider.overrideWithValue(storage), pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: (_) => const [])))], child: const RasqApp()));
    await tester.pumpAndSettle();
    final c = ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
    c.read(routerProvider).push<MediaEditResult>(Routes.mediaEditorPro, extra: ProMediaEditorArgs(bytes: png, name: 'a.png', mimeType: 'image/png'));
    await settle(tester);
    final editor = tester.state<ProImageEditorState>(find.byType(ProImageEditor));
    final a = TextLayer(text: 'いちばん下');
    final b = TextLayer(text: 'まんなか');
    final top = TextLayer(text: 'いちばん上');
    for (final l in [a, b, top]) {
      editor.addLayer(l, blockSelectLayer: true);
    }
    await settle(tester);
    List<String> order() => [for (final l in editor.activeLayers) (l as TextLayer).text];
    expect(order(), ['いちばん下', 'まんなか', 'いちばん上']);

    final button = find.byKey(proMediaEditorBarKey('layers'));
    await tester.ensureVisible(button);
    await settle(tester);
    await tester.tap(button);
    await settle(tester);
    expect(find.byKey(const ValueKey('media.pro.layers.list')), findsOneWidget);
    // 一覧は上ほど前。
    double y(String id) => tester.getCenter(find.byKey(ValueKey('media.pro.layers.$id'))).dy;
    expect(y(top.id), lessThan(y(a.id)));

    // 押す → いちばん前、もう一度 → 戻る。
    await tester.tap(find.byKey(ValueKey('media.pro.layers.${a.id}')));
    await settle(tester);
    expect(order().last, 'いちばん下');
    await tester.tap(find.byKey(ValueKey('media.pro.layers.${a.id}')));
    await settle(tester);
    expect(order(), ['いちばん下', 'まんなか', 'いちばん上']);

    // 隠す → 外れる、見せる → 元の位置。
    await tester.tap(find.byKey(ValueKey('media.pro.layers.eye.${b.id}')).first);
    await settle(tester);
    expect(order(), ['いちばん下', 'いちばん上']);
    expect(find.byKey(ValueKey('media.pro.layers.hidden.${b.id}')), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('media.pro.layers.eye.${b.id}')).last);
    await settle(tester);
    expect(order(), ['いちばん下', 'まんなか', 'いちばん上']);
  });
}
