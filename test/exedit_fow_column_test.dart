import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/media/exedit/exedit_screen.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

// D-755: 2 カラムのときの ExEdit の FOW は右に出し、いじっているものに被るなら逆の側へ。
void main() {
  const slots = [FowColumnSlot(x: 72, width: 700), FowColumnSlot(x: 772, width: 500)];

  test('被らなければ右', () {
    expect(exEditFowColumn(slots: slots, fowWidth: 640, fowTop: 500, avoid: const Rect.fromLTWH(400, 60, 500, 280)), 1);
    expect(exEditFowColumn(slots: const [FowColumnSlot(x: 0, width: 800)], fowWidth: 640, fowTop: 0, avoid: const Rect.fromLTWH(0, 0, 10, 10)), 0);
  });

  test('右が被るなら、被りの少ない左へ', () {
    expect(exEditFowColumn(slots: slots, fowWidth: 640, fowTop: 100, avoid: const Rect.fromLTWH(900, 60, 300, 280)), 0);
  });

  test('左のほうが被るなら右のまま', () {
    expect(exEditFowColumn(slots: slots, fowWidth: 640, fowTop: 100, avoid: const Rect.fromLTWH(200, 60, 620, 280)), 1);
  });
}
