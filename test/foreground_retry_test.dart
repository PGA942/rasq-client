import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/media/foreground_retry.dart';

// D-778: 裏に回っている間に失敗した書き出しの手順は、前に戻ってからやり直す。前にいたまま失敗したものはそのまま。
void main() {
  test('前にいたまま失敗: やり直さずに投げる', () async {
    final w = ForegroundWatch.manual();
    var calls = 0;
    await expectLater(runInForeground(() async {
      calls++;
      throw StateError('broken');
    }, watch: w), throwsStateError);
    expect(calls, 1);
  });

  test('手順の間に裏へ回って失敗: 前に戻るのを待ってやり直す', () async {
    final w = ForegroundWatch.manual();
    var calls = 0;
    final logs = <String>[];
    final done = runInForeground(() async {
      calls++;
      if (calls == 1) {
        w.setForeground(false); // 書き出しの途中で裏へ
        throw StateError('interrupted');
      }
      return 'ok';
    }, watch: w, log: logs.add);
    await Future<void>.delayed(Duration.zero);
    expect(calls, 1, reason: '裏にいる間は待つ');
    w.setForeground(true);
    expect(await done, 'ok');
    expect(calls, 2);
    expect(logs.single, contains('retry 1'));
  });

  test('やり直しは決めた回数まで', () async {
    final w = ForegroundWatch.manual();
    var calls = 0;
    final f = runInForeground(() async {
      calls++;
      w.setForeground(false);
      scheduleMicrotask(() => w.setForeground(true));
      throw StateError('again');
    }, watch: w, retries: 2);
    await expectLater(f, throwsStateError);
    expect(calls, 3);
  });
}
