import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_model.dart';

// D-713: PlusEdit モードの中身(レイヤー・オブジェクト・音声の分離・書き出しの指示)。
void main() {
  const s = Duration(seconds: 1);
  PlusEditObject video(String id, {int layer = 0, Duration start = Duration.zero, Duration length = const Duration(seconds: 5)}) =>
      PlusEditObject(id: id, kind: PlusEditKind.video, layer: layer, start: start, length: length, path: '/tmp/$id.mp4', name: '$id.mp4');

  final base = PlusEditProject(canvas: const Size(1280, 720), objects: [video('v1'), video('v2', layer: 1, start: s * 2)]);

  test('動かす: 重なるところへは動かさない、0 秒より前にしない', () {
    expect(base.move('v2', start: s * 10, layer: 1).byId('v2')!.start, s * 10);
    expect(base.move('v2', start: Duration.zero, layer: 0).byId('v2')!.layer, 1, reason: 'v1 と重なる');
    expect(base.move('v2', start: -s, layer: 3).byId('v2')!.start, Duration.zero);
    expect(base.layerCount, 4);
  });

  test('音声を分離: 動画は無音、同じ時間の音声オブジェクトが空いているレイヤーに。音声を消すと動画の音が戻る', () {
    final p = base.splitAudio('v1', newId: 'a1');
    final v = p.byId('v1')!, a = p.byId('a1')!;
    expect((v.audioSplit, v.linkId), (true, 'a1'));
    expect((a.kind, a.start, a.length, a.linkId), (PlusEditKind.audio, v.start, v.length, 'v1'));
    expect(a.layer, 2, reason: 'レイヤー 1 は v2 と重なる');
    expect(p.splitAudio('v1', newId: 'a2'), same(p), reason: '2 度目は分けない');
    expect(p.remove('a1').byId('v1')!.audioSplit, isFalse);
  });

  test('書き出し: 動画はレイヤーの順に 1 つずつ、音声トラック、時間つきの色の補正、ぼかし、全体の長さ', () {
    var p = base.splitAudio('v1', newId: 'a1').replace(base.byId('v2')!.copyWith(opacity: 0.5, x: 0.5, y: 0.25, scale: 0.5, chromaKey: const Color(0xFF00FF00)));
    p = p.add(const PlusEditObject(id: 'f1', kind: PlusEditKind.filter, layer: 3, start: Duration(seconds: 1), length: Duration(seconds: 2), brightness: 0.2)).copyWith(blur: 3);
    final r = p.toRenderData(id: 'x')!;
    final layers = r.composition!.layers;
    expect(layers.length, 2);
    expect(layers[0].clips.single.volume, 0, reason: '音声を分離した動画は無音');
    expect(layers[1].opacity, 0.5);
    expect(layers[1].clips.single.timelineStart, s * 2);
    expect(layers[1].clips.single.transform!.offset, const Offset(640, 180));
    expect(layers[1].clips.single.transform!.size, const Size(640, 360));
    expect(layers[1].clips.single.chromaKey, isNotNull);
    expect(r.audioTracks.single.startTime, Duration.zero);
    expect(r.audioTracks.single.endTime, s * 5);
    expect((r.colorFilters.single.startTime, r.colorFilters.single.endTime), (s, s * 3));
    expect(r.blur, 3);
    expect(r.endTime, s * 7);
    expect(PlusEditProject(canvas: const Size(10, 10)).toRenderData(id: 'y'), isNull, reason: '動画が要る');
  });

  test('色の補正の行列: 何もしなければ単位、明るさは足し算', () {
    final id = plusEditColorMatrix();
    expect(id, [1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0].map((e) => closeTo(e, 1e-9)).toList());
    final b = plusEditColorMatrix(brightness: 0.1);
    expect(b[4], closeTo(25.5, 1e-9));
    expect(plusEditColorMatrix(saturation: -1)[0], closeTo(0.2126, 1e-9));
  });

  test('両端のハンドル (D-714): 左は始まりと素材の開始を一緒に、右は長さ。素材の残り・重なり・0.1 秒で止まる', () {
    const o = PlusEditObject(id: 'v', kind: PlusEditKind.video, layer: 0, start: Duration(seconds: 2), length: Duration(seconds: 3), path: '/v.mp4', sourceIn: Duration(seconds: 1), sourceLength: Duration(seconds: 6));
    final p = PlusEditProject(canvas: const Size(10, 10), objects: [o]);
    final a = p.trimStart('v', s).byId('v')!;
    expect((a.start, a.length, a.sourceIn), (s * 3, s * 2, s * 2));
    final b = p.trimStart('v', -s * 5).byId('v')!;
    expect((b.start, b.sourceIn), (s, Duration.zero), reason: '素材の頭より前へは伸びない');
    expect(p.trimEnd('v', s * 10).byId('v')!.length, s * 5, reason: '素材の残り 5 秒まで');
    expect(p.trimEnd('v', -s * 10).byId('v')!.length, const Duration(milliseconds: 100));
  });

  test('再生速度 (D-714): 長さはそのまま、素材の残りに収まらなければ短く。書き出しは速さを変えた素材を頭から使う', () {
    const o = PlusEditObject(id: 'v', kind: PlusEditKind.video, layer: 0, start: Duration.zero, length: Duration(seconds: 4), path: '/v.mp4', sourceLength: Duration(seconds: 6));
    var p = PlusEditProject(canvas: const Size(10, 10), objects: [o]).splitAudio('v', newId: 'a');
    p = p.setSpeed('v', 2).setSpeed('a', 2);
    final v = p.byId('v')!;
    expect((v.speed, v.length, v.sourceSpan), (2.0, s * 3, s * 6));
    expect(p.byId('a')!.speed, 2);
    final jobs = p.speedJobs(idPrefix: 'j');
    expect(jobs.length, 1, reason: '分離した動画と音声は同じ 1 本');
    final seg = jobs.values.single.videoSegments!.single;
    expect((seg.playbackSpeed, seg.startTime, seg.endTime), (2.0, Duration.zero, s * 6));
    final r = p.toRenderData(id: 'x', speedRendered: {PlusEditProject.speedKey(v): '/fast.mp4'})!;
    final clip = r.composition!.layers.single.clips.single;
    expect((clip.startTime, clip.endTime), (Duration.zero, s * 3));
    expect(r.audioTracks.single.path, '/fast.mp4');
    expect(p.setSpeed('v', 10).byId('v')!.speed, 4, reason: '4 倍まで');
  });
}
