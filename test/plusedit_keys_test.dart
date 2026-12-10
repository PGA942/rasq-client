import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_export.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_model.dart';

// D-732: パラメーターの中間点(区間ごとの値と変化のしかた)。
void main() {
  test('中間点が無ければ今まで通り(始め → 終わり、1 つの区間)', () {
    const p = PlusEditParam(0, end: 100, animated: true);
    expect(p.segments, hasLength(1));
    expect(p.valueAt(0.5), closeTo(50, 1e-9));
    expect(const PlusEditParam(7, end: 100).valueAt(0.5), 7, reason: '変化させなければ始めのまま');
  });

  test('中間点で区間に分かれ、区間ごとの変化のしかたで動く', () {
    const p = PlusEditParam(0, end: 0, animated: true, mids: [PlusEditKey(0.5, 100, curve: 'accel')]);
    final s = p.segments;
    expect([for (final x in s) (x.from, x.to, x.curve)], [(0.0, 100.0, 'linear'), (100.0, 0.0, 'accel')]);
    expect(p.valueAt(0.25), closeTo(50, 1e-9), reason: '前半は直線');
    expect(p.valueAt(0.5), closeTo(100, 1e-9));
    expect(p.valueAt(0.75), closeTo(100 - 100 * 0.25, 1e-9), reason: '後半は加速度(0.5 の 2 乗)');
    expect(p.valueAt(1), closeTo(0, 1e-9));
  });

  test('区間の値・変化のしかた・区切りの位置を変える。分ける / 消す / 位置に足す', () {
    var p = const PlusEditParam(0, end: 100, animated: true);
    p = p.splitSegment(0);
    expect(p.mids, [const PlusEditKey(0.5, 50)]);
    p = p.withSegment(1, from: 80, to: 10, curve: 'easeIn');
    expect(p.mids.single.value, 80, reason: '区間 2 の始まり = 中間点');
    expect(p.end, 10);
    expect(p.mids.single.curve, 'easeIn');
    p = p.withSegment(0, from: 5, curve: 'decel');
    expect((p.start, p.curve), (5.0, 'decel'));
    p = p.withBoundary(0, 0.9);
    expect(p.mids.single.t, 0.9);
    p = p.withBoundary(0, 2);
    expect(p.mids.single.t, closeTo(0.99, 1e-9), reason: '端には寄せない');
    p = p.addMidAt(0.3);
    expect([for (final k in p.mids) k.t], [0.3, closeTo(0.99, 1e-9)]);
    expect(identical(p.addMidAt(0.3), p), isTrue, reason: '同じ所には足さない');
    expect(identical(p.addMidAt(0), p), isTrue, reason: '両端には足さない');
    p = p.removeMid(0);
    expect(p.mids, hasLength(1));
    expect(p.removeMid(5).mids, hasLength(1), reason: '最後の区間には中間点が無い');
  });

  test('オブジェクトの制御点 (D-737): 足すと変化させているパラメーターに同じ位置の中間点、消すと一緒に消える。変化させ始めたら点に揃える', () {
    const o = PlusEditObject(id: 'o', kind: PlusEditKind.shape, layer: 0, start: Duration.zero, length: Duration(seconds: 4), effects: [
      PlusEditEffect(id: 'e', spec: 'fan', params: {'angle': PlusEditParam(0, end: 100, animated: true), 'radius': PlusEditParam(0.3)}),
    ]);
    final a = o.withPoint(0.5);
    expect(a.points, [0.5]);
    expect(a.segmentCount, 2);
    expect(a.segmentBounds(1), (0.5, 1.0));
    expect(a.segmentAt(0.2), 0);
    expect(a.segmentAt(0.5), 1);
    expect(a.effects.single.params['angle']!.mids.single.t, 0.5);
    expect(a.effects.single.params['angle']!.mids.single.value, closeTo(50, 1e-9), reason: 'そこでのいまの値');
    expect(a.effects.single.params['radius']!.mids, isEmpty, reason: '変化させていないものはそのまま');
    expect(identical(a.withPoint(0.505), a), isTrue, reason: 'すぐ近くには足さない');
    // 変化させ始めた半径を点に揃える。
    final r = a.effects.single.params['radius']!.copyWith(animated: true).syncedTo(a.points);
    expect([for (final k in r.mids) (k.t, k.value)], [(0.5, 0.3)]);
    // 消す。
    final b = a.withoutPoint(0.5);
    expect(b.points, isEmpty);
    expect(b.effects.single.params['angle']!.mids, isEmpty);
    // 複製は別の id で、制御点も写す。
    final d = a.duplicate('o2', layer: 3, start: const Duration(seconds: 5));
    expect((d.id, d.layer, d.start), ('o2', 3, const Duration(seconds: 5)));
    expect(d.points, [0.5]);
  });

  test('既定のパラメーターの変化 (D-744): 値の欄は始め、変化させたものは props に。時間で値が変わり、フレームの道で書き出す。制御点も同じ', () {
    const o = PlusEditObject(id: 'v', kind: PlusEditKind.video, layer: 0, start: Duration.zero, length: Duration(seconds: 4), path: '/tmp/v.mp4');
    expect(o.param('opacity').start, 1);
    expect(o.hasFrameEffects, isFalse);
    final a = o.withProp('opacity', const PlusEditParam(1, end: 0, animated: true));
    expect(a.opacity, 1, reason: '値の欄は始め');
    expect(a.propAt('opacity', 0.5), closeTo(0.5, 1e-9));
    expect(a.hasAnimatedProps, isTrue);
    expect(a.hasFrameEffects, isTrue, reason: '合成では変えられない');
    // 変化をやめると props から消え、値の欄だけ。
    final b = a.withProp('opacity', const PlusEditParam(0.3));
    expect((b.opacity, b.props.isEmpty, b.propAt('opacity', 0.9)), (0.3, true, 0.3));
    // 位置の変化: 変形あつかい、時間で動く。
    final m = o.withProp('x', const PlusEditParam(0, end: 0.5, animated: true));
    expect(m.isTransformed, isTrue);
    expect(m.rectAt(const Size(100, 100), 1).left, closeTo(50, 1e-9));
    // 制御点は既定のパラメーターにも入る。
    final p = a.withPoint(0.5);
    expect(p.props['opacity']!.mids.single.t, 0.5);
    expect(p.withoutPoint(0.5).props['opacity']!.mids, isEmpty);
    expect(o.withProp('groupLayers', const PlusEditParam(3.4)).groupLayers, 3);
  });

  test('再生速度の変化 (D-745): 素材の位置は速さを積み上げた量。書き出し直しの仕事と音は出さない', () {
    const o = PlusEditObject(id: 'v', kind: PlusEditKind.video, layer: 0, start: Duration(seconds: 1), length: Duration(seconds: 4), path: '/tmp/v.mp4');
    // 一定の速さ 2 → 今まで通り。
    final c = o.copyWith(speed: 2);
    expect(c.sourceTimeAt(const Duration(seconds: 2)), const Duration(seconds: 2));
    expect(c.sourceSpan, const Duration(seconds: 8));
    // 1 → 3 に直線で変える: 半分(2 秒)までに ∫(1 + 2u)du = 0.75 → 3 秒ぶん、全体で 2 倍 → 8 秒ぶん。
    final a = o.withProp('speed', const PlusEditParam(1, end: 3, animated: true));
    expect(a.speedAnimated, isTrue);
    expect(a.sourceTimeAt(const Duration(seconds: 3)).inMilliseconds, closeTo(3000, 5));
    expect(a.sourceSpan.inMilliseconds, closeTo(8000, 5));
    final p = PlusEditProject(canvas: const Size(1280, 720), objects: [a]);
    expect(p.speedJobs(idPrefix: 't'), isEmpty, reason: '書き出し直さない(フレームの道で取る)');
    expect(plusEditAudioTracks(p), isEmpty, reason: '速さを変えている間の音は出さない');
    expect(p.needsFrameRender, isTrue);
    expect(plusEditFramePlan(p, [const Duration(seconds: 3)])['v']!.single.$2.inMilliseconds, closeTo(3000, 5));
  });

  test('制御点を動かす (D-771): 中間点も一緒に、隣の点と両端は越えない', () {
    const o = PlusEditObject(id: 'o', kind: PlusEditKind.shape, layer: 0, start: Duration.zero, length: Duration(seconds: 4), points: [0.3, 0.6], props: {
      'opacity': PlusEditParam(0, end: 1, animated: true, mids: [PlusEditKey(0.3, 0.2), PlusEditKey(0.6, 0.9)]),
    }, effects: [
      PlusEditEffect(id: 'e', spec: 'fan', params: {'angle': PlusEditParam(0, end: 100, animated: true, mids: [PlusEditKey(0.3, 10), PlusEditKey(0.6, 70)]), 'radius': PlusEditParam(0.3)}),
    ]);
    final a = o.movePoint(0.3, 0.4);
    expect(a.points, [0.4, 0.6]);
    expect([for (final k in a.props['opacity']!.mids) (k.t, k.value)], [(0.4, 0.2), (0.6, 0.9)], reason: '値はそのまま');
    expect(a.effects.single.params['angle']!.mids.first.t, 0.4);
    expect(o.movePoint(0.3, 0.9).points.first, closeTo(0.59, 1e-9), reason: '隣の点の手前まで');
    expect(o.movePoint(0.3, -1).points.first, closeTo(0.01, 1e-9), reason: '端の手前まで');
    expect(o.movePoint(0.6, 2).points.last, closeTo(0.99, 1e-9));
    expect(identical(o.movePoint(0.45, 0.5), o), isTrue, reason: '点が無ければそのまま');
  });
}

