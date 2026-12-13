import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/swing/wagara.dart';

/// D-911 / D-914: 既定のアイコン(Swing の柄)と、対になる柄の円形の濃さ。
void main() {
  test('対になる柄は真ん中で消え、外側で最大 40%', () {
    final g = swingPairFade(const Size(1080, 1920));
    expect(g.colors.first.a, 0);
    expect(g.colors.last.a, closeTo(swingPairMaxOpacity, 0.01));
    expect(swingPairMaxOpacity, 0.4);
  });

  test('同じ id なら同じ柄', () {
    expect(wagaraSeedOf('abc'), wagaraSeedOf('abc'));
    expect(wagaraSeedOf('abc'), isNot(wagaraSeedOf('abd')));
  });

  test('既定のアイコンは正方形の PNG', () async {
    final png = await renderSwingIcon(42, size: 64);
    final codec = await ui.instantiateImageCodec(png);
    final frame = await codec.getNextFrame();
    expect(frame.image.width, 64);
    expect(frame.image.height, 64);
  });
}
