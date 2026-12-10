import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_model.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_render.dart' show plusEditBuiltinSpec;

// D-781: 画面の大きさを基準にした値は、画面(素材の動画)の画素で見せる・打つ。持つ値は割合のまま。
void main() {
  const canvas = Size(1920, 1080);

  test('倍率: 幅 / 高さ / 短い辺 / 短い辺 1080 の画素', () {
    final fan = plusEditBuiltinSpec('fan')!;
    expect(fan.param('cx')!.pxFactor(canvas), 1920);
    expect(fan.param('cy')!.pxFactor(canvas), 1080);
    expect(fan.param('radius')!.pxFactor(canvas), 1080);
    expect(fan.param('infill')!.pxFactor(const Size(1280, 720)), closeTo(720 / 1080, 1e-9));
    expect(fan.param('angle')!.pxFactor(canvas), 1, reason: '角度は画面に依らない');
    expect(plusEditBuiltinSpec('groupMove')!.param('dx')!.px, 'w');
  });

  test('画素で見せる宣言: 範囲・既定値を画素に、整数、名前に (px)', () {
    final r = plusEditBuiltinSpec('fan')!.param('radius')!.inPixels(canvas);
    expect((r.min, r.max, r.integer, r.shownInPixels), (0.0, 1080.0, true, true));
    expect(r.value, closeTo(378, 1e-9));
    expect(r.labelFor('ja'), '半径 (px)');
    expect(identical(r.inPixels(canvas), r), isTrue, reason: '二度は掛けない');
    final angle = plusEditBuiltinSpec('fan')!.param('angle')!;
    expect(identical(angle.inPixels(canvas), angle), isTrue);
  });

  test('値の換算: 始め・終わり・中間点をみな同じ倍率で', () {
    const p = PlusEditParam(0.25, end: 0.5, animated: true, mids: [PlusEditKey(0.5, 0.75)]);
    final s = p.scaledBy(1080);
    expect((s.start, s.end, s.mids.single.value), (270.0, 540.0, 810.0));
    expect(s.scaledBy(1 / 1080).start, closeTo(0.25, 1e-12));
  });
}
