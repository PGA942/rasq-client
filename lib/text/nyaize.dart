import 'package:rasq_design/rasq_design.dart';

/// 猫の話し方 (D-891)。Cat のアカウントの本文の**文字の部分だけ**に当てる(コード・リンク・メンション・ハッシュタグ・
/// 絵文字は変えない)。
///
/// - 日本語: な → にゃ、ナ → ニャ、ﾅ → ﾆｬ
/// - 韓国語: 初声 ㄴ の ㅏ / ㅓ を ㅑ / ㅕ に(나 → 냐・너 → 녀。パッチム付きも 난 → 냔・날 → 냘・남 → 냠)。
///   文末の終結語尾(다・요・어・아・지・네・까・죠・야 で文が終わるところ)の後に 냥(고양이다. → 고양이다냥.)
/// - 中国語(本文にかなが無く、漢字があるときだけ。日本語の「終了」「3秒」を変えないため):
///   A: 吗・妙・秒・庙・了 → 喵 / B: 。！？ の手前に 喵(すでに 喵 なら足さない)
/// - 英語: na → nya(大文字は YA)、morning → mornyan、everyone → everynyan(Misskey と同じ)
String nyaize(String text, {bool chinese = false}) {
  var s = text.replaceAll('な', 'にゃ').replaceAll('ナ', 'ニャ').replaceAll('ﾅ', 'ﾆｬ');
  s = _korean(s);
  if (chinese) s = _chinese(s);
  s = s.replaceAllMapped(RegExp('(?<=n)a', caseSensitive: false), (m) => m[0] == 'A' ? 'YA' : 'ya');
  s = s.replaceAllMapped(RegExp('(?<=morn)ing', caseSensitive: false), (m) => m[0] == 'ING' ? 'YAN' : 'yan');
  s = s.replaceAllMapped(RegExp('(?<=every)one', caseSensitive: false), (m) => m[0] == 'ONE' ? 'NYAN' : 'nyan');
  return s;
}

const _hangulBase = 0xAC00, _hangulEnd = 0xD7A3;
const _initialN = 2; // ㄴ
const _medialA = 0, _medialEo = 4; // ㅏ / ㅓ(+2 で ㅑ / ㅕ)

String _korean(String s) {
  final out = StringBuffer();
  for (final r in s.runes) {
    if (r >= _hangulBase && r <= _hangulEnd) {
      final v = r - _hangulBase;
      final initial = v ~/ (21 * 28), medial = (v % (21 * 28)) ~/ 28;
      if (initial == _initialN && (medial == _medialA || medial == _medialEo)) {
        out.writeCharCode(r + 2 * 28);
        continue;
      }
    }
    out.writeCharCode(r);
  }
  // 文末の終結語尾の後に 냥(句読点・行末の手前。もう 냥 が付いていれば足さない)。
  return out.toString().replaceAllMapped(RegExp(r'([다요어아지네까죠야])(?=[.!?。！？~…]|\s*$)', multiLine: true), (m) => '${m[1]}냥');
}

String _chinese(String s) => s.replaceAll(RegExp('[吗妙秒庙了]'), '喵').replaceAllMapped(RegExp('(?<!喵)([。！？])'), (m) => '喵${m[1]}');

final _kana = RegExp(r'[぀-ヿｦ-ﾟ]');
final _han = RegExp(r'[一-鿿]');

/// 本文の部品に [nyaize] を当てる(文字の部分だけ。コードの部分はそのまま、MFM の箱の中は入れ子ごと)。
/// 中国語のルールを当てるかは本文の文字の部分ぜんたいで決める(かなが 1 字でもあれば日本語として当てない)。
List<RasqSpan> nyaizeSpans(List<RasqSpan> spans) {
  final all = StringBuffer();
  void collect(List<RasqSpan> list) {
    for (final s in list) {
      if (s is RasqTextSpan && !s.code) all.write(s.text);
      if (s is RasqTransformSpan) collect(s.children);
    }
  }

  collect(spans);
  final text = all.toString();
  final chinese = _han.hasMatch(text) && !_kana.hasMatch(text);
  List<RasqSpan> walk(List<RasqSpan> list) => [
        for (final s in list)
          switch (s) {
            RasqTextSpan(code: false) => RasqTextSpan(nyaize(s.text, chinese: chinese), bold: s.bold, italic: s.italic, strike: s.strike, small: s.small),
            RasqTransformSpan() when s.fn != 'code' && s.fn != 'plain' => RasqTransformSpan(s.fn, args: s.args, children: walk(s.children)),
            _ => s,
          },
      ];
  return walk(spans);
}
