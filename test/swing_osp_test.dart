import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:rasq_client/features/swing/osp/swing_osp_band.dart';
import 'package:rasq_client/features/swing/osp/swing_osp_scene.dart';

/// Swing OSP (D-893): 場面の中身をバイト列にして戻す / 舞台の下の帯に書いて、縮めて再圧縮しても読める。
void main() {
  const p = OspPoint.new;
  final scene = SwingOspScene(
    objects: [
      OspObject(source: const OspSource(OspSourceKind.attachment, 1), position: p(800, 3000), size: ospSizeFromFraction(0.3), swipe: OspSwipe.forward, path: 1, followTangent: true),
      const OspObject(source: OspSource(OspSourceKind.poll, 0), position: OspPoint(3000, 3000), angle: 32, visible: false),
      const OspObject(source: OspSource(OspSourceKind.thread, 2), position: OspPoint(2048, 600), swipe: OspSwipe.free),
      const OspObject(source: OspSource(OspSourceKind.link, 0), position: OspPoint(4095, 0), size: 64),
    ],
    paths: [
      OspPath(start: p(800, 3000), segments: [const OspSegment.cubic(OspPoint(1200, 1000), OspPoint(2800, 1000), OspPoint(3200, 3000)), OspSegment.line(p(800, 3000))], closed: true),
      OspPath(start: p(0, 0), segments: [OspSegment.line(p(4095, 4095))], active: false),
    ],
    controls: [const OspControl(position: OspPoint(3200, 3000), radius: 40, visible: true), const OspControl(position: OspPoint(10, 10), active: false)],
    scripts: [
      OspScript(trigger: OspTrigger.touchControl, a: 0, b: 0, once: true, actions: [OspAction(OspOp.show, [1]), OspAction.summon(2, p(2048, 2048)), OspAction(OspOp.controlOn, [1])]),
      OspScript(trigger: OspTrigger.tap, a: 1, actions: [OspAction(OspOp.vote, [0])]),
      OspScript(trigger: OspTrigger.collide, a: 0, b: 2, actions: [OspAction(OspOp.pathOn, [2]), OspAction(OspOp.setPath, [2, 2]), OspAction(OspOp.openSwing, [1])]),
      OspScript(trigger: OspTrigger.start, actions: [OspAction(OspOp.play)]),
    ],
  );

  test('場面をバイト列にして戻す(置くもの 7 バイト・座標 12 ビット・属性 16 ビット)', () {
    final bytes = scene.encode();
    expect(SwingOspScene.decode(bytes), scene);
    // 頭 6 + 置くもの 4×7 + 軌道 (1+3+1+9+3) + (1+3+1+3) + 制御点 2×5 + スクリプト。
    expect(bytes.length, lessThan(120));
    final o = scene.objects.first;
    expect((o.attrs >> 8, o.followTangent, o.swipe, o.path), (0, true, OspSwipe.forward, 1));
    expect(ospSizeToFraction(ospSizeFromFraction(0.3)), closeTo(0.3, 0.01));
    expect(scene.scripts.first.actions[1].point, p(2048, 2048));
  });

  test('範囲外の参照・壊れたバイト列は断る', () {
    expect(() => SwingOspScene(objects: const [OspObject(source: OspSource(OspSourceKind.attachment, 0), position: OspPoint(0, 0), path: 3)]).encode(), throwsA(isA<SwingOspFormatError>()));
    expect(() => SwingOspScene(scripts: [OspScript(trigger: OspTrigger.tap, a: 5, actions: const [])]).encode(), throwsA(isA<SwingOspFormatError>()));
    expect(() => OspAction(OspOp.show), throwsA(isA<SwingOspFormatError>()));
    final bytes = scene.encode();
    expect(() => SwingOspScene.decode(bytes.sublist(0, bytes.length - 3)), throwsA(isA<SwingOspFormatError>()));
    expect(() => SwingOspScene.decode([9, 0, 0, 0, 0, 0]), throwsA(isA<SwingOspFormatError>()));
  });

  img.Image photo(int w, int h, {int seed = 1}) {
    final rnd = math.Random(seed);
    final im = img.Image(width: w, height: h, numChannels: 3);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final n = rnd.nextInt(30) - 15;
        final wave = (40 * math.sin(x / 29 + y / 17)).round();
        im.setPixelRgb(x, y, (80 + 140 * x / w + n + wave).clamp(0, 255), (150 + 50 * y / h + n).clamp(0, 255), (60 + n - wave).clamp(0, 255));
      }
    }
    return im;
  }

  SwingOspBand? served(Uint8List rgba, int h, {required double scale, required int quality}) {
    var im = img.Image.fromBytes(width: ospBandWidth, height: h, bytes: rgba.buffer, numChannels: 4);
    if (scale != 1) im = img.copyResize(im, width: (ospBandWidth * scale).round(), interpolation: img.Interpolation.average);
    final back = img.decodeJpg(img.encodeJpg(im, quality: quality, chroma: img.JpegChroma.yuv420))!.convert(numChannels: 4);
    return ospReadBand(back.getBytes(order: img.ChannelOrder.rgba), back.width, back.height);
  }

  test('帯に書いて、縮めて再圧縮しても読める(1024 / 768 px で JPEG 80)', () {
    final payload = scene.encode();
    final stage = photo(ospBandWidth, 768);
    final (rgba, h) = ospAppendBand(stage.getBytes(order: img.ChannelOrder.rgba), 768, payload);
    final rows = ospBandRows(payload.length);
    expect(h, 768 + rows * ospCell);
    for (final (scale, q) in [(1.0, 92), (1.0, 80), (0.75, 80)]) {
      final band = served(rgba, h, scale: scale, quality: q);
      expect(band, isNotNull, reason: 'x$scale q$q');
      expect(band!.scene, scene);
      expect(band.stageHeight, closeTo(768 * scale, 2));
    }
  });

  test('大きな場面(複数のブロック)も読める', () {
    final big = SwingOspScene(
      objects: [for (var i = 0; i < 32; i++) OspObject(source: OspSource(OspSourceKind.attachment, i % 4), position: p(i * 120, 4095 - i * 120), angle: i * 8)],
      paths: [
        for (var i = 0; i < 6; i++)
          OspPath(start: p(i * 600, 0), segments: [for (var k = 0; k < 6; k++) OspSegment.cubic(p(k * 500, i * 600), p(k * 600, 100), p(k * 650, 4000 - i * 300))]),
      ],
      scripts: [for (var i = 0; i < 20; i++) OspScript(trigger: OspTrigger.tap, a: i, actions: [OspAction(OspOp.hide, [i]), OspAction(OspOp.show, [i + 1])])],
    );
    final payload = big.encode();
    expect(payload.length, greaterThan(400));
    final (rgba, h) = ospAppendBand(photo(ospBandWidth, 600, seed: 3).getBytes(order: img.ChannelOrder.rgba), 600, payload);
    expect(served(rgba, h, scale: 1, quality: 85)?.scene, big);
  });

  test('帯の無い写真からは何も読まない', () {
    final im = photo(1024, 700, seed: 5);
    expect(ospReadBand(im.getBytes(order: img.ChannelOrder.rgba), 1024, 700), isNull);
  });
}
