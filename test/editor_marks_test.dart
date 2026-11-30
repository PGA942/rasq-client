import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pro_image_editor/pro_image_editor.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/features/plugins/editor_marks.dart';
import 'package:rasq_client/features/plugins/media_plugin_panel.dart';
import 'package:rasq_client/features/plugins/pro_media_editor_screen.dart';
import 'package:rasq_client/features/settings/settings_dsl.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

// D-785 / D-786: QR・透かしのオブジェクト。
void main() {
  test('透かしの設定: 保存して戻す(知らないマスク・空の文字は既定に)', () {
    const c = WatermarkConfig(name: false, sharedByRasq: true, mask: 'symbols', symbols: '★', opacity: 0.5);
    final back = WatermarkConfig.fromMap(c.toMap());
    expect((back.name, back.sharedByRasq, back.mask, back.symbols, back.opacity), (false, true, 'symbols', '★', 0.5));
    final odd = WatermarkConfig.fromMap(const {'mask': 'nope', 'text': '  ', 'opacity': 9});
    expect((odd.mask, odd.text, odd.opacity), ('text', 'SAMPLE', 1.0));
  });

  testWidgets('透かしを描く: マスクごとに何か描かれ、なしなら(名前も切れば)何も描かない', (tester) async {
    Future<int> lit(WatermarkConfig c) async {
      final rec = ui.PictureRecorder();
      WatermarkPainter(c, displayName: 'タロ', handle: 'taro').paint(Canvas(rec), const Size(160, 90));
      final img = (await tester.runAsync(() => rec.endRecording().toImage(160, 90)))!;
      final d = (await tester.runAsync(() => img.toByteData(format: ui.ImageByteFormat.rawRgba)))!;
      var n = 0;
      for (var i = 3; i < d.lengthInBytes; i += 4) {
        if (d.getUint8(i) > 0) n++;
      }
      return n;
    }

    for (final m in ['text', 'symbols', 'noise']) {
      expect(await lit(WatermarkConfig(mask: m, name: false, opacity: 1)), greaterThan(50), reason: m);
    }
    expect(await lit(const WatermarkConfig(mask: 'none', name: false)), 0);
    expect(await lit(const WatermarkConfig(mask: 'none', name: true, opacity: 1)), greaterThan(0), reason: '名前だけ');
  });

  testWidgets('通常の編集: QR は自分のプロフィールを既定に置いて覚え、透かしは設定を保存して絵いっぱいに置く', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAIAAAABCAYAAAD0In+KAAAADklEQVR4nGP4z8AAQv8BD/kD/YURmXYAAAAASUVORK5CYII=');
    final storage = MemorySessionStorage({SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key})});
    await tester.pumpWidget(ProviderScope(overrides: [sessionStorageProvider.overrideWithValue(storage), pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: (_) => const [])))], child: const RasqApp()));
    await tester.pumpAndSettle();
    final c = ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
    c.read(routerProvider).push<MediaEditResult>(Routes.mediaEditorPro, extra: ProMediaEditorArgs(bytes: png, name: 'a.png', mimeType: 'image/png'));
    Future<void> settle() async {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await settle();
    final editor = tester.state<ProImageEditorState>(find.byType(ProImageEditor));
    Future<void> press(String id) async {
      final b = find.byKey(proMediaEditorBarKey(id));
      await tester.ensureVisible(b);
      await settle();
      await tester.tap(b);
      await settle();
    }

    await press('qr');
    final field = tester.widget<TextField>(find.descendant(of: find.byKey(const ValueKey('media.pro.qr.text')), matching: find.byType(TextField)));
    final me = fakeSession().account;
    expect(field.controller!.text, 'https://${me.instance}/@${me.handle}');
    await tester.tap(find.text('置く').last);
    await settle();
    expect(editor.activeLayers.single.meta?['rasqQr'], 'https://${me.instance}/@${me.handle}');
    expect(c.read(settingsAreaProvider(editorMarksArea)).value?['qr'], 'https://${me.instance}/@${me.handle}');

    await press('watermark');
    await tester.tap(find.byKey(const ValueKey('media.pro.watermark.mask.noise')));
    await settle();
    await tester.tap(find.text('置く').last);
    await settle();
    expect(editor.activeLayers.last.meta?['rasqWatermark'], isTrue);
    expect((c.read(settingsAreaProvider(editorMarksArea)).value?['watermark'] as Map)['mask'], 'noise');
  });
}
