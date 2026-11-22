// テーマの色の計算 (D-661): 背景の停止点・コントラスト・読める明るさへの寄せ。Flutter に依らない素の Dart。
//
// 停止点・合成・コントラストは rasq-central `src/tag_themes/look.rs`(登録のときの検査)と同じ式。変えるときは両方と、
// 両方のテストにある同じ表を直す。
import 'dart:math' as math;

import 'icon_theme_codec.dart';

/// 文字と背景の最低のコントラスト(登録で断るのも、表示で直すのも、これ)。
const themeTextContrast = 4.5;

/// 強調色(ボタン・タブ・印)と背景の最低のコントラスト。断らずに、表示のときに寄せる。
const themeAccentContrast = 3.0;

/// `hover` を中身の下に重ねる濃さ。
const themeHoverAlpha = 0.24;

/// 停止点の間を何等分して確かめるか(間のほうが暗くなることがある)。
const _steps = 8;

/// 相対輝度(0〜1)。
double themeLuminance(List<num> c) {
  double f(num v) {
    final x = v / 255;
    return x <= 0.03928 ? x / 12.92 : math.pow((x + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * f(c[0]) + 0.7152 * f(c[1]) + 0.0722 * f(c[2]);
}

double themeContrast(List<num> a, List<num> b) => _ratio(themeLuminance(a), themeLuminance(b));

double _ratio(double a, double b) => (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05);

/// [color] の、[over] のどれに対しても保てるコントラスト(= いちばん悪い所)。
double themeWorstContrast(List<num> color, Iterable<List<num>> over) {
  final l = themeLuminance(color);
  return over.fold(double.infinity, (worst, c) => math.min(worst, _ratio(l, themeLuminance(c))));
}

List<double> themeMix(List<num> a, List<num> b, double t) => [for (var i = 0; i < 3; i++) a[i] + (b[i] - a[i]) * t];

/// HSL で色相 / 明るさをずらす(仮組みの shift)。明るさは 0.03〜0.95 に収めるが、**元の色がその外なら元の明るさまでは許す**
/// (真っ白を指定したら真っ白。前は 242 の灰色になっていた)。
List<int> themeShiftRgb(List<num> c, double hue, double light) {
  final h = iconThemeRgbToHsl(c);
  final l = math.min(math.max(0.95, h[2]), math.max(math.min(0.03, h[2]), h[2] + light));
  return iconThemeHslToRgb([h[0] + hue, h[1], l]);
}

/// 背景の塗りの停止点([bg] は、アニメのゆらぎを足した後の色)。
List<List<int>> themeBackgroundStops(IconThemeBg mode, int gradient, List<int> bg) => mode != IconThemeBg.gradient
    ? [bg]
    : switch (gradient % 4) {
        0 => [bg, themeShiftRgb(bg, 0, -0.14)],
        1 => [bg, themeShiftRgb(bg, 55, 0.04)],
        2 => [themeShiftRgb(bg, 0, 0.16), bg, themeShiftRgb(bg, 0, -0.08)],
        _ => [themeShiftRgb(bg, -45, 0.06), bg, themeShiftRgb(bg, 70, 0.02)],
      };

/// 背景に現れる色の標本(停止点と、その間)。
List<List<num>> themeBackgroundSamples(IconThemeBg mode, int gradient, List<int> bg) {
  final stops = themeBackgroundStops(mode, gradient, bg);
  return [
    stops.first,
    for (var i = 1; i < stops.length; i++)
      for (var s = 1; s <= _steps; s++) themeMix(stops[i - 1], stops[i], s / _steps),
  ];
}

const _black = [0, 0, 0];
const _white = [255, 255, 255];

/// [over] の上で読みやすいほうの、白か黒。
List<int> themeBlackOrWhite(Iterable<List<num>> over) =>
    themeWorstContrast(_black, over) >= themeWorstContrast(_white, over) ? _black : _white;

/// [color] の色相と鮮やかさを保ったまま、[over] の上で [min] 以上になる明るさへ寄せる([lighter] = 明るいほうへ)。
/// 足りていれば、そのまま。端(白 / 黒)まで行っても足りなければ端。
List<int> themeReadableShade(List<int> color, Iterable<List<num>> over, {required double min, required bool lighter}) {
  final lums = [for (final c in over) themeLuminance(c)];
  bool enough(List<num> c) {
    final l = themeLuminance(c);
    return lums.every((o) => _ratio(l, o) >= min);
  }

  if (enough(color)) return color;
  final hsl = iconThemeRgbToHsl(color);
  for (var i = 1; i <= 100; i++) {
    final l = lighter ? hsl[2] + i / 100 : hsl[2] - i / 100;
    if (l <= 0 || l >= 1) break;
    final c = iconThemeHslToRgb([hsl[0], hsl[1], l]);
    if (enough(c)) return c;
  }
  return lighter ? _white : _black;
}
