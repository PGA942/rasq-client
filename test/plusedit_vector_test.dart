import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pro_image_editor/pro_image_editor.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_model.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_render.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_vector.dart';

// D-773 / D-774: 通常の編集の描いた線・テキストは絵にせずデータのまま PlusEdit へ(向き・反転も持つ)。
void main() {
  Future<int Function(int x, int y)> render(WidgetTester tester, PlusEditObject o) async {
    final p = PlusEditProject(canvas: const Size(64, 64), objects: [o]);
    final img = (await tester.runAsync(() => renderPlusEditFrame(project: p, at: Duration.zero, out: const Size(64, 64), frames: const {}, specOf: (_) => null)))!;
    final data = (await tester.runAsync(() => img.toByteData(format: ui.ImageByteFormat.rawRgba)))!;
    return (int x, int y) => data.getUint8((y * 64 + x) * 4) + data.getUint8((y * 64 + x) * 4 + 1) + data.getUint8((y * 64 + x) * 4 + 2);
  }

  test('持ってくる形: ベクターは種類・データ・中身の大きさ・向きのまま', () {
    final layer = TextLayer(text: 'A', color: Colors.white);
    final objs = plusEditObjectsFromLayers(
      [PlusEditLayerImport(kind: PlusEditKind.text, data: {'layer': layer.toMap()}, size: const Size(40, 20), offset: Offset.zero, rotation: 30, flipX: true)],
      reference: const Size(400, 200),
      firstLayer: 1,
      start: Duration.zero,
      length: const Duration(seconds: 2),
      newId: () => 't',
    );
    final o = objs.single;
    expect((o.kind, o.contentSize, o.rotation, o.flipX, o.isVector, o.canRotate), (PlusEditKind.text, const Size(40, 20), 30.0, true, true, true));
    expect(plusEditLayerOf(o), isA<TextLayer>());
    expect(o.hasFrameEffects, isTrue);
  });

  testWidgets('描いた線(四角の塗り)を、枠に収めて描く', (tester) async {
    final paint = PaintLayer(
      item: PaintedModel(mode: PaintMode.rect, offsets: const [Offset(0, 0), Offset(40, 40)], erasedOffsets: const [], color: Colors.white, strokeWidth: 2, opacity: 1, fill: true),
      rawSize: const Size(40, 40),
      opacity: 1,
    );
    final o = PlusEditObject(id: 'p', kind: PlusEditKind.paint, layer: 0, start: Duration.zero, length: const Duration(seconds: 1), data: {'layer': paint.toMap()}, contentSize: const Size(40, 40), x: 0.25, y: 0.25, scale: 0.5);
    final px = await render(tester, o);
    expect(px(32, 32), greaterThan(600), reason: '真ん中(枠の中)は白');
    expect(px(4, 4), lessThan(30), reason: '枠の外は黒');
  });

  testWidgets('テキストを描き、背景の角丸も', (tester) async {
    final text = TextLayer(text: 'WWWW', color: Colors.white, background: const Color(0xFFFF0000), scale: 2);
    final o = PlusEditObject(id: 't', kind: PlusEditKind.text, layer: 0, start: Duration.zero, length: const Duration(seconds: 1), data: {'layer': text.toMap()}, contentSize: const Size(200, 60));
    final px = await render(tester, o);
    var lit = 0;
    for (var x = 0; x < 64; x += 2) {
      if (px(x, 32) > 30) lit++;
    }
    expect(lit, greaterThan(10), reason: '真ん中の行に背景と文字');
  });
}
