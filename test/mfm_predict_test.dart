import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/compose/composer_sheet.dart';
import 'package:rasq_client/features/compose/mfm_picker_fow.dart';

// D-760: MFM の予測を # と同じく `$` だけでも。説明でも引ける。`[` が無ければ書式も。
void main() {
  const fns = [MfmFn('shake', 'ぶるぶる'), MfmFn('spin', '回転する'), MfmFn('x2', '大きく')];
  const markup = [MfmFn('太字', '文字を太く', prefix: '**', suffix: '**')];
  List<String>? names(String text) => mfmPredictAt(text, text.length, functions: fns, markup: markup)?.hits.map((f) => f.name).toList();

  test(r'$ だけで全部の関数、$[ も今まで通り', () {
    expect(names(r'ゆれる $'), ['shake', 'spin', 'x2']);
    expect(names(r'ゆれる $[sh'), ['shake']);
    expect(mfmPredictAt(r'ゆれる $[sh', 9, functions: fns)!.start, 4);
  });

  test('名前の頭か説明で引く。[ が無ければ書式も', () {
    expect(names(r'$s'), ['shake', 'spin']);
    expect(names(r'$回転'), ['spin']);
    expect(names(r'$太'), ['太字']);
    expect(names(r'$[太'), isEmpty, reason: r'$[ のあとは関数だけ');
  });

  test(r'US$ のような英数字の後ろ・空白のあとは出さない', () {
    expect(names(r'US$'), isNull);
    expect(names(r'$sh '), isNull);
    expect(names(r'ねこ'), isNull);
  });
}
