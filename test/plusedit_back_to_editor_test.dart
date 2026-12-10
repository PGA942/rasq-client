import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_model.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_render.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_screen.dart';
import 'package:rasq_client/features/plugins/media_plugin_panel.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

// D-770: PlusEdit から通常の編集に戻る。手を加えていない動画・音声は 1 本に、ほかは透明なコマ(連番の PNG)に焼き込む。
void main() {
  const v = PlusEditObject(id: 'v', kind: PlusEditKind.video, layer: 0, start: Duration.zero, length: Duration(seconds: 4), path: '/v.mp4', sourceLength: Duration(seconds: 4));
  const fx = PlusEditObject(id: 'w', kind: PlusEditKind.video, layer: 2, start: Duration.zero, length: Duration(seconds: 2), path: '/w.mp4', effects: [PlusEditEffect(id: 'e', spec: 'rotate3d')]);
  const shape = PlusEditObject(id: 's', kind: PlusEditKind.shape, layer: 1, start: Duration.zero, length: Duration(seconds: 3), effects: [PlusEditEffect(id: 'f', spec: 'fan')]);
  const audio = PlusEditObject(id: 'a', kind: PlusEditKind.audio, layer: 3, start: Duration.zero, length: Duration(seconds: 1), path: '/a.m4a');

  test('分け方: 効果の無い動画・音声は動画に、図形と効果の掛かった動画はコマに(その音は動画の側に残す)', () {
    final split = plusEditSplitForEditor(const PlusEditProject(canvas: Size(1280, 720), objects: [v, fx, shape, audio], blur: 3));
    expect([for (final o in split.base!.objects) o.id], ['v', 'w-audio', 'a']);
    expect(split.base!.blur, 3, reason: 'ぼかしは動画の側');
    expect([for (final o in split.overlay.objects) o.id], ['w', 's']);
    expect(split.overlay.byId('w')!.audioSplit, isTrue, reason: 'コマに焼く動画は無音');
    expect(split.overlay.blur, 0);
    expect(plusEditSplitForEditor(const PlusEditProject(canvas: Size(1280, 720), objects: [fx, shape])).base, isNull, reason: '動画が残らなければ全部を 1 本に');
  });

  test('グループの効果が掛かった動画もコマに。元のままの動画は書き出し直さない', () {
    const g = PlusEditObject(id: 'g', kind: PlusEditKind.group, layer: 0, start: Duration.zero, length: Duration(seconds: 1), groupLayers: 1, effects: [PlusEditEffect(id: 'e', spec: 'rotate3d')]);
    final split = plusEditSplitForEditor(PlusEditProject(canvas: const Size(1280, 720), objects: [g, v.copyWith(layer: 1), audio.copyWith(layer: 5)]));
    expect([for (final o in split.overlay.objects) o.id], ['g', 'v']);
    expect(plusEditIsUntouchedOriginal(const PlusEditProject(canvas: Size(1280, 720), objects: [v]), '/v.mp4'), isTrue);
    expect(plusEditIsUntouchedOriginal(const PlusEditProject(canvas: Size(1280, 720), objects: [v], blur: 1), '/v.mp4'), isFalse);
    expect(plusEditIsUntouchedOriginal(PlusEditProject(canvas: const Size(1280, 720), objects: [v.copyWith(sourceIn: const Duration(seconds: 1))]), '/v.mp4'), isFalse);
  });

  test('連番のコマ: 番号 = 素材の時刻 × 速さ、無いコマは null', () {
    final dir = Directory.systemTemp.createTempSync('exedit-seq');
    addTearDown(() => dir.deleteSync(recursive: true));
    File(plusEditSequenceFrame(dir.path, 45)).writeAsBytesSync([1]);
    const seqBase = PlusEditObject(id: 'q', kind: PlusEditKind.image, layer: 1, start: Duration(seconds: 1), length: Duration(seconds: 3), sourceIn: Duration(milliseconds: 500), sequenceFps: 30);
    final seq = PlusEditObject(id: seqBase.id, kind: seqBase.kind, layer: 1, start: seqBase.start, length: seqBase.length, path: dir.path, sourceIn: seqBase.sourceIn, sequenceFps: 30);
    expect(seq.sequenceFrameAt(const Duration(seconds: 2)), plusEditSequenceFrame(dir.path, 45), reason: '(0.5 + 1) × 30');
    expect(seq.sequenceFrameAt(const Duration(milliseconds: 500)), isNull, reason: '始まる前');
    final overlay = MediaEditorOverlay(dir: dir.path, fps: 30);
    expect(overlay.frameAt(const Duration(milliseconds: 1500)), plusEditSequenceFrame(dir.path, 45));
    expect(overlay.frameAt(const Duration(seconds: 3)), isNull, reason: '無いコマは重ねない');
  });

  testWidgets('透明な焼き込み: 地を塗らない', (tester) async {
    final p = PlusEditProject(canvas: const Size(32, 32), objects: [shape.copyWith(length: const Duration(seconds: 1))]);
    final img = (await tester.runAsync(() => renderPlusEditFrame(project: p, at: Duration.zero, out: const Size(32, 32), frames: const {}, specOf: plusEditBuiltinSpec, transparent: true)))!;
    final data = (await tester.runAsync(() => img.toByteData(format: ui.ImageByteFormat.rawRgba)))!;
    expect(data.getUint8(3), 0, reason: '隅は透明');
  });

  testWidgets('「通常の編集に戻る」は通常の編集から来たときだけ', (tester) async {
    Future<void> pump(bool back) async {
      final manager = OverlayManager();
      await tester.pumpWidget(ProviderScope(
        overrides: [overlayManagerProvider.overrideWithValue(manager)],
        child: MaterialApp(
          key: ValueKey(back),
          theme: RasqTheme.light(),
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: OverlayHost(manager: manager, child: PlusEditScreen(project: const PlusEditProject(canvas: Size(1280, 720), objects: [v]), backToEditor: back, preview: (_, _, _) => const ColoredBox(color: Colors.black))),
        ),
      ));
      await tester.pumpAndSettle();
    }

    await pump(false);
    expect(find.byKey(const ValueKey('exedit.backToEditor')), findsNothing);
    await pump(true);
    expect(find.byKey(const ValueKey('exedit.backToEditor')), findsOneWidget);
    expect(find.byTooltip('通常の編集に戻る'), findsOneWidget);
  });
}
