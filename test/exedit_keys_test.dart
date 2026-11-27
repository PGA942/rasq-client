import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/media/exedit/exedit_model.dart';

// D-732: パラメーターの中間点(区間ごとの値と変化のしかた)。
void main() {
  test('中間点が無ければ今まで通り(始め → 終わり、1 つの区間)', () {
    const p = ExEditParam(0, end: 100, animated: true);
    expect(p.segments, hasLength(1));
    expect(p.valueAt(0.5), closeTo(50, 1e-9));
    expect(const ExEditParam(7, end: 100).valueAt(0.5), 7, reason: '変化させなければ始めのまま');
  });

  test('中間点で区間に分かれ、区間ごとの変化のしかたで動く', () {
    const p = ExEditParam(0, end: 0, animated: true, mids: [ExEditKey(0.5, 100, curve: 'accel')]);
    final s = p.segments;
    expect([for (final x in s) (x.from, x.to, x.curve)], [(0.0, 100.0, 'linear'), (100.0, 0.0, 'accel')]);
    expect(p.valueAt(0.25), closeTo(50, 1e-9), reason: '前半は直線');
    expect(p.valueAt(0.5), closeTo(100, 1e-9));
    expect(p.valueAt(0.75), closeTo(100 - 100 * 0.25, 1e-9), reason: '後半は加速度(0.5 の 2 乗)');
    expect(p.valueAt(1), closeTo(0, 1e-9));
  });

  test('区間の値・変化のしかた・区切りの位置を変える。分ける / 消す / 位置に足す', () {
    var p = const ExEditParam(0, end: 100, animated: true);
    p = p.splitSegment(0);
    expect(p.mids, [const ExEditKey(0.5, 50)]);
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
}
