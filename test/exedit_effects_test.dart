import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/media/exedit/exedit_effects.dart';
import 'package:rasq_client/features/media/exedit/exedit_export.dart';
import 'package:rasq_client/features/media/exedit/exedit_model.dart';
import 'package:rasq_client/features/media/exedit/exedit_render.dart';

// D-715〜D-717: 配下の効果・グループ・パラメーターの変化・組み込みの効果・フレームの道。
void main() {
  const s = Duration(seconds: 1);

  test('カーブ: 直線 / 加速度 / イージング、プラグインの表は補間', () {
    expect(exEditCurve('linear', 0.5), 0.5);
    expect(exEditCurve('accel', 0.5), 0.25);
    expect(exEditCurve('decel', 0.5), 0.75);
    expect(exEditCurve('easeInOut', 0.5), closeTo(0.5, 1e-9));
    expect(exEditCurve('easeIn', 1), 1);
    expect(exEditCurve('plugin:x/bounce', 0.25, tables: {'plugin:x/bounce': [0, 1, 0]}), 0.5);
    expect(exEditCurve('unknown', 0.3), 0.3);
  });

  test('パラメーターの変化: 動かさなければ始めの値、動かせば始め → 終わりをカーブで', () {
    const fixed = ExEditParam(10, end: 50);
    expect(fixed.valueAt(0.5), 10);
    const moving = ExEditParam(10, end: 50, animated: true, curve: 'accel');
    expect(moving.valueAt(0.5), 20);
    final e = const ExEditEffect(id: 'e', spec: 'fan').withParam('angle', const ExEditParam(0, end: 180, animated: true));
    final v = e.valuesAt(0.5, exEditBuiltinSpec('fan'));
    expect(v['angle'], 90);
    expect(v['radius'], 0.35, reason: '宣言の既定値で埋める');
  });

  test('グループ: 置いたレイヤーの下 N レイヤーの、置いた時間のオブジェクトに、自分の効果のあとでかかる', () {
    const rot = ExEditEffect(id: 'r', spec: 'rotate3d');
    const noise = ExEditEffect(id: 'n', spec: 'noise');
    const v = ExEditObject(id: 'v', kind: ExEditKind.video, layer: 2, start: Duration.zero, length: Duration(seconds: 4), path: '/v.mp4', effects: [rot]);
    const far = ExEditObject(id: 'w', kind: ExEditKind.video, layer: 5, start: Duration.zero, length: Duration(seconds: 4), path: '/w.mp4');
    const g = ExEditObject(id: 'g', kind: ExEditKind.group, layer: 0, start: Duration(seconds: 1), length: Duration(seconds: 2), groupLayers: 3, effects: [noise]);
    final p = ExEditProject(canvas: const Size(100, 100), objects: [v, far, g]);
    expect(p.effectsFor(v, Duration.zero).map((e) => e.$1.id), ['r']);
    expect(p.effectsFor(v, s * 2).map((e) => e.$1.id), ['r', 'n']);
    expect(p.effectsFor(far, s * 2), isEmpty, reason: 'レイヤー 5 は範囲外');
    expect(p.needsFrameRender, isTrue);
    expect(ExEditProject(canvas: const Size(1, 1), objects: const [far]).needsFrameRender, isFalse);
  });

  test('書き出しの上限: 1080p に収める・60fps・5 分', () {
    expect(exEditOutputSize(const Size(3840, 2160)), const Size(1920, 1080));
    expect(exEditOutputSize(const Size(1080, 1920)), const Size(1080, 1920));
    expect(exEditOutputSize(const Size(2160, 3840)), const Size(1080, 1920));
    expect(exEditOutputSize(const Size(1280, 720)), const Size(1280, 720));
    const long = ExEditObject(id: 'v', kind: ExEditKind.video, layer: 0, start: Duration.zero, length: Duration(minutes: 6), path: '/v.mp4');
    expect(exEditLimitError(ExEditProject(canvas: const Size(1, 1), objects: const [long])), isNotNull);
    expect(exEditFrameTimes(Duration.zero, s, 60).length, 60);
    expect(exEditFrameTimes(s, s * 2, 30).first, s);
  });

  test('フレームの計画: 再生速度と素材の開始を効かせ、見えている時だけ', () {
    const o = ExEditObject(id: 'v', kind: ExEditKind.video, layer: 0, start: Duration(seconds: 1), length: Duration(seconds: 2), path: '/v.mp4', sourceIn: Duration(seconds: 3), speed: 2);
    final p = ExEditProject(canvas: const Size(1, 1), objects: const [o]);
    final plan = exEditFramePlan(p, [Duration.zero, s, const Duration(milliseconds: 1500), s * 3]);
    expect(plan['v'], [(1, s * 3), (2, s * 4)]);
  });

  test('音声: 音声のオブジェクトと分離していない動画の音、無音のものは入れない', () {
    const v = ExEditObject(id: 'v', kind: ExEditKind.video, layer: 0, start: Duration.zero, length: Duration(seconds: 2), path: '/v.mp4');
    const muted = ExEditObject(id: 'm', kind: ExEditKind.video, layer: 1, start: Duration.zero, length: Duration(seconds: 2), path: '/m.mp4', volume: 0);
    const a = ExEditObject(id: 'a', kind: ExEditKind.audio, layer: 2, start: Duration(seconds: 1), length: Duration(seconds: 1), path: '/a.m4a');
    final tracks = exEditAudioTracks(ExEditProject(canvas: const Size(1, 1), objects: const [v, muted, a]));
    expect(tracks.map((t) => t.path), ['/v.mp4', '/a.m4a']);
    expect((tracks[1].startTime, tracks[1].endTime), (s, s * 2));
  });

  testWidgets('色収差は RGB の位置をずらし、ビネットは中心を保って端を暗くする', (tester) async {
    const size = Size(40, 40);
    final shaders = (await tester.runAsync(ExEditShaders.load))!;
    final recorder = ui.PictureRecorder();
    Canvas(recorder)
      ..drawColor(const Color(0xFF808080), BlendMode.src)
      ..drawRect(const Rect.fromLTWH(17, 17, 6, 6), Paint()..color = Colors.white);
    final picture = recorder.endRecording();
    final source = (await tester.runAsync(() => picture.toImage(40, 40)))!;
    picture.dispose();
    addTearDown(source.dispose);

    Future<List<int>> pixel(List<ExEditEffect> effects, int x, int y) async {
      final image = ExEditObject(id: 'img', kind: ExEditKind.image, layer: 0,
          start: Duration.zero, length: s, effects: effects);
      final rendered = (await tester.runAsync(() => renderExEditFrame(
        project: ExEditProject(canvas: size, objects: [image]),
        at: Duration.zero,
        out: size,
        frames: {'img': source},
        specOf: exEditBuiltinSpec,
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

    const rgb = ExEditEffect(id: 'r', spec: 'chromatic', params: {
      'simple': ExEditParam(0), 'rx': ExEditParam(0.125),
      'gy': ExEditParam(-0.125), 'bx': ExEditParam(-0.125),
    });
    expect(await pixel([rgb], 25, 20), [255, 128, 128]);
    expect(await pixel([rgb], 20, 15), [128, 255, 128]);
    expect(await pixel([rgb], 15, 20), [128, 128, 255]);

    const simple = ExEditEffect(id: 's', spec: 'chromatic', params: {
      'angle': ExEditParam(90), 'distance': ExEditParam(0.125),
    });
    expect(await pixel([simple], 20, 25), [255, 128, 128]);

    const vignette = ExEditEffect(id: 'v', spec: 'vignette');
    expect(await pixel([vignette], 20, 20), [255, 255, 255]);
    expect((await pixel([vignette], 0, 0)).first, lessThan(80));
  });

  testWidgets('1 フレームを描く: 扇形の図形 + ノイズ + 3D 回転、外は黒', (tester) async {
    const fan = ExEditObject(id: 'f', kind: ExEditKind.shape, layer: 0, start: Duration.zero, length: Duration(seconds: 2), effects: [
      ExEditEffect(id: 'e1', spec: 'fan', params: {'radius': ExEditParam(0.4), 'angle': ExEditParam(360)}),
      ExEditEffect(id: 'e2', spec: 'noise', params: {'amount': ExEditParam(0.1)}),
      ExEditEffect(id: 'e3', spec: 'rotate3d', params: {'rz': ExEditParam(10)}),
    ]);
    final p = ExEditProject(canvas: const Size(64, 64), objects: const [fan]);
    final shaders = await tester.runAsync(ExEditShaders.load);
    final img = (await tester.runAsync(() => renderExEditFrame(project: p, at: Duration.zero, out: const Size(64, 64), frames: const {}, specOf: exEditBuiltinSpec, shaders: shaders)))!;
    final data = (await tester.runAsync(() => img.toByteData(format: ui.ImageByteFormat.rawRgba)))!;
    int px(int x, int y, int c) => data.getUint8((y * 64 + x) * 4 + c);
    expect(px(32, 32, 0) + px(32, 32, 1) + px(32, 32, 2), greaterThan(150), reason: '扇形の真ん中は色');
    expect(px(1, 1, 0) + px(1, 1, 1) + px(1, 1, 2), lessThan(10), reason: '外は黒');
    expect(shaders!.programs.keys.toSet(), ExEditShader.values.toSet(), reason: 'シェーダーが読める');
  });
}
