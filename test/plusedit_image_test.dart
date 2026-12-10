import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_model.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_render.dart';

// D-767: 通常の編集で置いたレイヤーを PlusEdit の絵のオブジェクトに。D-768 のプリセットも同じ道。
void main() {
  test('レイヤーの位置と大きさ: 画面の縦横比の枠に収めたときに、元と同じ場所・大きさ', () {
    var n = 0;
    final objs = plusEditObjectsFromLayers(
      const [
        PlusEditLayerImport(path: '/a.png', size: Size(100, 50), offset: Offset(100, -50), name: 'ねこ'),
        PlusEditLayerImport(path: '/b.png', size: Size(0, 10), offset: Offset.zero),
      ],
      reference: const Size(400, 200),
      firstLayer: 1,
      start: const Duration(seconds: 1),
      length: const Duration(seconds: 3),
      newId: () => 'i${n++}',
    );
    expect(objs, hasLength(1), reason: '大きさの無いものは捨てる');
    final o = objs.single;
    expect((o.kind, o.layer, o.start, o.length, o.name), (PlusEditKind.image, 1, const Duration(seconds: 1), const Duration(seconds: 3), 'ねこ'));
    // 画面 800×400 で: 枠 = 縦横比 2:1、絵 2:1 → 枠いっぱい = 200×100、中心は (400+200, 200-100)。
    final r = o.rectAt(const Size(800, 400), 0);
    expect(r.center.dx, closeTo(600, 1e-6));
    expect(r.center.dy, closeTo(100, 1e-6));
    expect(r.width, closeTo(200, 1e-6));
    expect(o.hasFrameEffects, isTrue, reason: '絵はフレームの道で書き出す');
  });

  testWidgets('書き出しのフレーム: 絵のオブジェクトを枠に収めて描く', (tester) async {
    final rec = ui.PictureRecorder();
    Canvas(rec).drawRect(const Rect.fromLTWH(0, 0, 8, 8), Paint()..color = Colors.white);
    final still = (await tester.runAsync(() => rec.endRecording().toImage(8, 8)))!;
    const o = PlusEditObject(id: 'i', kind: PlusEditKind.image, layer: 0, start: Duration.zero, length: Duration(seconds: 1), path: '/i.png', x: 0.5, y: 0.5, scale: 0.5);
    final p = PlusEditProject(canvas: const Size(64, 64), objects: const [o]);
    final img = (await tester.runAsync(() => renderPlusEditFrame(project: p, at: Duration.zero, out: const Size(64, 64), frames: {'i': still}, specOf: (_) => null)))!;
    final data = (await tester.runAsync(() => img.toByteData(format: ui.ImageByteFormat.rawRgba)))!;
    int px(int x, int y) => data.getUint8((y * 64 + x) * 4);
    expect(px(48, 48), greaterThan(200), reason: '右下の 1/4 に絵');
    expect(px(16, 16), lessThan(10), reason: 'ほかは黒');
  });

  testWidgets('向き (D-773): 横長の絵を 90 度回すと縦長に', (tester) async {
    final rec = ui.PictureRecorder();
    Canvas(rec).drawRect(const Rect.fromLTWH(0, 0, 16, 4), Paint()..color = Colors.white);
    final still = (await tester.runAsync(() => rec.endRecording().toImage(16, 4)))!;
    const o = PlusEditObject(id: 'i', kind: PlusEditKind.image, layer: 0, start: Duration.zero, length: Duration(seconds: 1), path: '/i.png', rotation: 90);
    final p = PlusEditProject(canvas: const Size(64, 64), objects: const [o]);
    final img = (await tester.runAsync(() => renderPlusEditFrame(project: p, at: Duration.zero, out: const Size(64, 64), frames: {'i': still}, specOf: (_) => null)))!;
    final data = (await tester.runAsync(() => img.toByteData(format: ui.ImageByteFormat.rawRgba)))!;
    int px(int x, int y) => data.getUint8((y * 64 + x) * 4);
    expect(px(32, 4), greaterThan(200), reason: '縦に伸びる');
    expect(px(4, 32), lessThan(10), reason: '横は細い');
  });
}
