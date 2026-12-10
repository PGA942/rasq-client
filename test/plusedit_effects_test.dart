import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_effects.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_export.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_model.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_render.dart';

// D-715〜D-717: 配下の効果・グループ・パラメーターの変化・組み込みの効果・フレームの道。
void main() {
  const s = Duration(seconds: 1);

  test('カーブ: 直線 / 加速度 / イージング、プラグインの表は補間', () {
    expect(plusEditCurve('linear', 0.5), 0.5);
    expect(plusEditCurve('accel', 0.5), 0.25);
    expect(plusEditCurve('decel', 0.5), 0.75);
    expect(plusEditCurve('easeInOut', 0.5), closeTo(0.5, 1e-9));
    expect(plusEditCurve('easeIn', 1), 1);
    expect(plusEditCurve('plugin:x/bounce', 0.25, tables: {'plugin:x/bounce': [0, 1, 0]}), 0.5);
    expect(plusEditCurve('unknown', 0.3), 0.3);
  });

  test('パラメーターの変化: 動かさなければ始めの値、動かせば始め → 終わりをカーブで', () {
    const fixed = PlusEditParam(10, end: 50);
    expect(fixed.valueAt(0.5), 10);
    const moving = PlusEditParam(10, end: 50, animated: true, curve: 'accel');
    expect(moving.valueAt(0.5), 20);
    final e = const PlusEditEffect(id: 'e', spec: 'fan').withParam('angle', const PlusEditParam(0, end: 180, animated: true));
    final v = e.valuesAt(0.5, plusEditBuiltinSpec('fan'));
    expect(v['angle'], 90);
    expect(v['radius'], 0.35, reason: '宣言の既定値で埋める');
  });

  test('グループ: 置いたレイヤーの下 N レイヤーの、置いた時間のオブジェクトに、自分の効果のあとでかかる', () {
    const rot = PlusEditEffect(id: 'r', spec: 'rotate3d');
    const noise = PlusEditEffect(id: 'n', spec: 'noise');
    const v = PlusEditObject(id: 'v', kind: PlusEditKind.video, layer: 2, start: Duration.zero, length: Duration(seconds: 4), path: '/v.mp4', effects: [rot]);
    const far = PlusEditObject(id: 'w', kind: PlusEditKind.video, layer: 5, start: Duration.zero, length: Duration(seconds: 4), path: '/w.mp4');
    const g = PlusEditObject(id: 'g', kind: PlusEditKind.group, layer: 0, start: Duration(seconds: 1), length: Duration(seconds: 2), groupLayers: 3, effects: [noise]);
    final p = PlusEditProject(canvas: const Size(100, 100), objects: [v, far, g]);
    expect(p.effectsFor(v, Duration.zero).map((e) => e.$1.id), ['r']);
    expect(p.effectsFor(v, s * 2).map((e) => e.$1.id), ['r', 'n']);
    expect(p.effectsFor(far, s * 2), isEmpty, reason: 'レイヤー 5 は範囲外');
    expect(p.needsFrameRender, isTrue);
    expect(PlusEditProject(canvas: const Size(1, 1), objects: const [far]).needsFrameRender, isFalse);
  });

  test('書き出しの上限: 1080p に収める・60fps・5 分', () {
    expect(plusEditOutputSize(const Size(3840, 2160)), const Size(1920, 1080));
    expect(plusEditOutputSize(const Size(1080, 1920)), const Size(1080, 1920));
    expect(plusEditOutputSize(const Size(2160, 3840)), const Size(1080, 1920));
    expect(plusEditOutputSize(const Size(1280, 720)), const Size(1280, 720));
    const long = PlusEditObject(id: 'v', kind: PlusEditKind.video, layer: 0, start: Duration.zero, length: Duration(minutes: 6), path: '/v.mp4');
    expect(plusEditLimitError(PlusEditProject(canvas: const Size(1, 1), objects: const [long])), isNotNull);
    expect(plusEditFrameTimes(Duration.zero, s, 60).length, 60);
    expect(plusEditFrameTimes(s, s * 2, 30).first, s);
  });

  test('フレームの計画: 再生速度と素材の開始を効かせ、見えている時だけ', () {
    const o = PlusEditObject(id: 'v', kind: PlusEditKind.video, layer: 0, start: Duration(seconds: 1), length: Duration(seconds: 2), path: '/v.mp4', sourceIn: Duration(seconds: 3), speed: 2);
    final p = PlusEditProject(canvas: const Size(1, 1), objects: const [o]);
    final plan = plusEditFramePlan(p, [Duration.zero, s, const Duration(milliseconds: 1500), s * 3]);
    expect(plan['v'], [(1, s * 3), (2, s * 4)]);
  });

  test('音声: 音声のオブジェクトと分離していない動画の音、無音のものは入れない', () {
    const v = PlusEditObject(id: 'v', kind: PlusEditKind.video, layer: 0, start: Duration.zero, length: Duration(seconds: 2), path: '/v.mp4');
    const muted = PlusEditObject(id: 'm', kind: PlusEditKind.video, layer: 1, start: Duration.zero, length: Duration(seconds: 2), path: '/m.mp4', volume: 0);
    const a = PlusEditObject(id: 'a', kind: PlusEditKind.audio, layer: 2, start: Duration(seconds: 1), length: Duration(seconds: 1), path: '/a.m4a');
    final tracks = plusEditAudioTracks(PlusEditProject(canvas: const Size(1, 1), objects: const [v, muted, a]));
    expect(tracks.map((t) => t.path), ['/v.mp4', '/a.m4a']);
    expect((tracks[1].startTime, tracks[1].endTime), (s, s * 2));
  });

  testWidgets('色収差は RGB の位置をずらし、ビネットは中心を保って端を暗くする', (tester) async {
    const size = Size(40, 40);
    final shaders = (await tester.runAsync(PlusEditShaders.load))!;
    final recorder = ui.PictureRecorder();
    Canvas(recorder)
      ..drawColor(const Color(0xFF808080), BlendMode.src)
      ..drawRect(const Rect.fromLTWH(17, 17, 6, 6), Paint()..color = Colors.white);
    final picture = recorder.endRecording();
    final source = (await tester.runAsync(() => picture.toImage(40, 40)))!;
    picture.dispose();
    addTearDown(source.dispose);

    Future<List<int>> pixel(List<PlusEditEffect> effects, int x, int y) async {
      final image = PlusEditObject(id: 'img', kind: PlusEditKind.image, layer: 0,
          start: Duration.zero, length: s, effects: effects);
      final rendered = (await tester.runAsync(() => renderPlusEditFrame(
        project: PlusEditProject(canvas: size, objects: [image]),
        at: Duration.zero,
        out: size,
        frames: {'img': source},
        specOf: plusEditBuiltinSpec,
        shaders: shaders,
      )))!;
      try {
        final data = (await tester.runAsync(() => rendered.toByteData(format: ui.ImageByteFormat.rawRgba)))!;
        final offset = (y * 40 + x) * 4;
        return [for (var i = 0; i < 3; i++) data.getUint8(offset + i)];
      } finally {
        rendered.dispose();
      }
    }

    const rgb = PlusEditEffect(id: 'r', spec: 'chromatic', params: {
      'simple': PlusEditParam(0), 'rx': PlusEditParam(0.125),
      'gy': PlusEditParam(-0.125), 'bx': PlusEditParam(-0.125),
    });
    expect(await pixel([rgb], 25, 20), [255, 128, 128]);
    expect(await pixel([rgb], 20, 15), [128, 255, 128]);
    expect(await pixel([rgb], 15, 20), [128, 128, 255]);

    const simple = PlusEditEffect(id: 's', spec: 'chromatic', params: {
      'angle': PlusEditParam(90), 'distance': PlusEditParam(0.125),
    });
    expect(await pixel([simple], 20, 25), [255, 128, 128]);

    const vignette = PlusEditEffect(id: 'v', spec: 'vignette');
    expect(await pixel([vignette], 20, 20), [255, 255, 255]);
    expect((await pixel([vignette], 0, 0)).first, lessThan(80));
  });

  testWidgets('1 フレームを描く: 扇形の図形 + ノイズ + 3D 回転、外は黒', (tester) async {
    const fan = PlusEditObject(id: 'f', kind: PlusEditKind.shape, layer: 0, start: Duration.zero, length: Duration(seconds: 2), effects: [
      PlusEditEffect(id: 'e1', spec: 'fan', params: {'radius': PlusEditParam(0.4), 'angle': PlusEditParam(360)}),
      PlusEditEffect(id: 'e2', spec: 'noise', params: {'amount': PlusEditParam(0.1)}),
      PlusEditEffect(id: 'e3', spec: 'rotate3d', params: {'rz': PlusEditParam(10)}),
    ]);
    final p = PlusEditProject(canvas: const Size(64, 64), objects: const [fan]);
    final shaders = await tester.runAsync(PlusEditShaders.load);
    final img = (await tester.runAsync(() => renderPlusEditFrame(project: p, at: Duration.zero, out: const Size(64, 64), frames: const {}, specOf: plusEditBuiltinSpec, shaders: shaders)))!;
    final data = (await tester.runAsync(() => img.toByteData(format: ui.ImageByteFormat.rawRgba)))!;
    int px(int x, int y, int c) => data.getUint8((y * 64 + x) * 4 + c);
    expect(px(32, 32, 0) + px(32, 32, 1) + px(32, 32, 2), greaterThan(150), reason: '扇形の真ん中は色');
    expect(px(1, 1, 0) + px(1, 1, 1) + px(1, 1, 2), lessThan(10), reason: '外は黒');
    expect(shaders!.programs.keys.toSet(), PlusEditShader.values.toSet(), reason: 'シェーダーが読める');
  });
}
