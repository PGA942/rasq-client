import 'package:flutter/material.dart';
import 'package:rasq_design/rasq_design.dart';

import 'icon_theme/icon_theme_backdrop.dart' show themeColor;
import 'icon_theme/icon_theme_codec.dart';
import 'icon_theme/rasq_theme_spec.dart';
import 'icon_theme/theme_colors.dart';

/// ほかの人のテーマの見え方 (D-661): どの明暗で・どの色で出すか([resolveThemeLook])と、それを部品に届ける
/// [ThemeData]([themeLookData])。
///
/// - 明暗: `look.mode` の指定(そのページだけ)→ 見る人の明暗に合う色 → ある方。本人が「明暗を変えてよい」を切っていれば、
///   見る人の明暗に合う色があるときだけ出す。`look` が無ければ、背景と文字の色から明暗を決める。
/// - 読めない文字は白か黒に(それでも読めないグラデーションは単色に)。強調色とリンクは色相を保って明るさを寄せる。
///   粒子・フレームの色(飾り)は、指定のまま。
@immutable
class ResolvedThemeLook {
  const ResolvedThemeLook({required this.spec, required this.brightness, required this.samples, this.hover});

  /// 描くのに使う形(`basic` の色を、選んだ明暗のものに置き換えたもの)。
  final RasqThemeSpec spec;
  final Brightness brightness;

  /// 背景に現れる色。
  final List<List<num>> samples;

  /// 指定のホバーの色(重ねると文字が読めなくなるものは null = 既定)。
  final List<int>? hover;
}

/// [viewer] = 見ている人の明暗。[followBrightness] = テーマに明暗を変えられてよいか。出さないなら null。
ResolvedThemeLook? resolveThemeLook(RasqThemeSpec spec, Brightness viewer, {bool followBrightness = true}) {
  final look = spec.look;
  final wanted = switch (look?.mode) { RasqThemeMode.dark => Brightness.dark, RasqThemeMode.light => Brightness.light, _ => null };
  final bySide = <Brightness, ResolvedThemeLook>{};
  for (final (side, palette) in [(Brightness.dark, look?.dark), (Brightness.light, look?.light)]) {
    if (palette == null && wanted != side) continue;
    final r = _side(spec, palette);
    // 名乗った明暗と色が合わないものは使わない。
    if (r.brightness == side) bySide[side] = r;
  }
  if (bySide.isEmpty) {
    final r = _side(spec, null);
    bySide[r.brightness] = r;
  }
  if (!followBrightness) return bySide[viewer];
  return bySide[wanted ?? viewer] ?? bySide[viewer] ?? bySide.values.first;
}

ResolvedThemeLook _side(RasqThemeSpec spec, RasqThemePalette? p) {
  final b = spec.basic;
  final bg = p?.bg ?? b.bg;
  var text = p?.text ?? b.text;
  var mode = b.bgMode;
  var samples = themeBackgroundSamples(mode, b.gradient, bg);
  if (themeWorstContrast(text, samples) < themeTextContrast) {
    text = themeBlackOrWhite(samples);
    if (themeWorstContrast(text, samples) < themeTextContrast) {
      // 明るい所と暗い所の両方があるグラデーション: どの色の文字でも読めないので単色に。
      mode = IconThemeBg.solid;
      samples = themeBackgroundSamples(mode, b.gradient, bg);
      text = themeBlackOrWhite(samples);
    }
  }
  var hover = p?.hover;
  if (hover != null && themeWorstContrast(text, [for (final s in samples) themeMix(s, hover, themeHoverAlpha)]) < themeTextContrast) hover = null;
  final basic = IconThemeBasic(bgMode: mode, gradient: b.gradient, bg: bg, text: text, accent: p?.accent ?? b.accent, particle: b.particle, amount: b.amount, speed: b.speed, hint: b.hint);
  return ResolvedThemeLook(
    spec: basic == b ? spec : spec.copyWith(basic: basic),
    brightness: themeLuminance(text) > themeLuminance(bg) ? Brightness.dark : Brightness.light,
    samples: samples,
    hover: hover,
  );
}

/// 外の [ambient] を土台に、テーマの色を全部の役割へ届けたテーマ。明暗が違えば、その明暗の既定のテーマを土台にする
/// (片方の明暗の面や文字が残ると読めない)。
ThemeData themeLookData(ResolvedThemeLook look, ThemeData ambient) {
  final basic = look.spec.basic;
  final dark = look.brightness == Brightness.dark;
  final base = ambient.brightness == look.brightness ? ambient : (dark ? RasqTheme.dark() : RasqTheme.light()).copyWith(platform: ambient.platform);

  final bg = themeColor(basic.bg), text = themeColor(basic.text);
  List<int> rgb(List<num> c) => [for (final v in c) v.round()];
  Color onFill(List<int> fill) => themeColor(themeBlackOrWhite([fill]));

  // 面: 文字色へ少し寄せる。それで読めなくなるなら、逆(暗いテーマは黒、明るいテーマは白)へ。
  final away = dark ? const [0, 0, 0] : const [255, 255, 255];
  List<int> panel(double t) {
    final c = rgb(themeMix(basic.bg, basic.text, t));
    return themeContrast(basic.text, c) >= themeTextContrast ? c : rgb(themeMix(basic.bg, away, t));
  }

  final low = panel(0.03), container = panel(0.06), high = panel(0.10), highest = panel(0.14);

  // 薄い文字: 4.5:1 を切らない範囲でいちばん薄く(72% から)。
  var muted = 0.72;
  while (muted < 1 && look.samples.any((s) => themeContrast(themeMix(s, basic.text, muted), s) < themeTextContrast)) {
    muted += 0.04;
  }
  final variant = text.withValues(alpha: muted > 1 ? 1 : muted);

  final accentRgb = themeReadableShade(basic.accent, look.samples, min: themeAccentContrast, lighter: dark);
  final accent = themeColor(accentRgb), onAccent = onFill(accentRgb);
  final link = themeColor(themeReadableShade(basic.accent, look.samples, min: themeTextContrast, lighter: dark));
  // 強調色を薄く敷いた面(選択中・FAB)。
  final selectedRgb = rgb(themeMix(basic.bg, accentRgb, 0.24));
  final selected = themeColor(selectedRgb);
  final onSelected = themeContrast(basic.text, selectedRgb) >= themeTextContrast ? text : onFill(selectedRgb);

  final scheme = base.colorScheme.copyWith(
    primary: accent,
    onPrimary: onAccent,
    primaryContainer: selected,
    onPrimaryContainer: onSelected,
    secondary: accent,
    onSecondary: onAccent,
    secondaryContainer: selected,
    onSecondaryContainer: onSelected,
    tertiary: accent,
    onTertiary: onAccent,
    tertiaryContainer: selected,
    onTertiaryContainer: onSelected,
    surface: bg,
    onSurface: text,
    onSurfaceVariant: variant,
    surfaceDim: themeColor(low),
    surfaceBright: themeColor(high),
    surfaceContainerLowest: bg,
    surfaceContainerLow: themeColor(low),
    surfaceContainer: themeColor(container),
    surfaceContainerHigh: themeColor(high),
    surfaceContainerHighest: themeColor(highest),
    outline: text.withValues(alpha: 0.42),
    outlineVariant: text.withValues(alpha: 0.2),
    inverseSurface: text,
    onInverseSurface: bg,
    inversePrimary: themeColor(themeReadableShade(basic.accent, [basic.text], min: themeAccentContrast, lighter: !dark)),
    surfaceTint: Colors.transparent,
  );

  final recolored = RasqTheme.recolor(base, scheme);
  final data = recolored.copyWith(
    // 一番下に敷いた背景を見せる。
    scaffoldBackgroundColor: Colors.transparent,
    canvasColor: bg,
    cardColor: scheme.surfaceContainerLow,
    dividerColor: scheme.outlineVariant,
    hintColor: variant,
    disabledColor: text.withValues(alpha: 0.38),
    primaryColor: accent,
    appBarTheme: recolored.appBarTheme.copyWith(backgroundColor: bg),
    textSelectionTheme: TextSelectionThemeData(cursorColor: accent, selectionColor: accent.withValues(alpha: 0.3), selectionHandleColor: accent),
    extensions: [
      ...base.extensions.values.where((e) => e is! RasqTokens),
      (base.extension<RasqTokens>() ?? (dark ? RasqTokens.dark : RasqTokens.light)).copyWith(link: link, muted: variant, divider: scheme.outlineVariant, surfaceAlt: scheme.surfaceContainer),
    ],
  );
  final hover = look.hover;
  return RasqTheme.withHover(data, hover == null ? text.withValues(alpha: 0.08) : themeColor(hover).withValues(alpha: themeHoverAlpha));
}
