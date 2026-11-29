import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

// D-762: アクセストークンの名前 = RASQ_yymmdd_<英単語>。
void main() {
  test('日付は年の下 2 桁・月・日、最後は一覧の英単語', () {
    final n = rasqTokenName(now: DateTime(2026, 11, 29, 23, 59), random: Random(1));
    expect(n, matches(RegExp(r'^RASQ_261129_[a-z]+$')));
    expect(rasqTokenWords, contains(n.split('_').last));
    expect(rasqTokenName(now: DateTime(2027, 1, 5)), startsWith('RASQ_270105_'));
  });

  test('英単語はばらける', () {
    final words = {for (var i = 0; i < 40; i++) rasqTokenName(now: DateTime(2026, 11, 29), random: Random(i)).split('_').last};
    expect(words.length, greaterThan(10));
  });
}
