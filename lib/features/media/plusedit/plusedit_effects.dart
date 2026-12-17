import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show Matrix4;

import 'plusedit_audio.dart' show plusEditAudioShapeSpecs;
import 'plusedit_shapes.dart' show plusEditShapeSpecs;

/// **ExE プラグイン(効果)** (D-715、設計 docs/EXEDIT_PLUGINS_2026-11-27.md、ユーザー決定 2026-11-27「A をメインで、B の口も」)。
///
/// 種類:
/// - **カーブ**(トランジション): パラメーターの変化のしかた。0〜1 の進み → 0〜1 の値。
/// - **変形**(3D 回転): 時刻とパラメーター → 4×4 の行列。
/// - **画面効果**(エッジ抽出・ノイズ): (A) ホストに組み込んだシェーダー([PlusEditShader])を、パラメーターつきで並べる。
///   (B) wasm でフレームごとに RGBA を加工する口(書き出しだけ)。
/// - **図形**(扇形): 時刻とパラメーター → 描く命令。図形のオブジェクトの中身になる。
///
/// 組み込みの効果は下の [plusEditBuiltinEffects]。プラグインの効果はマニフェストの `exedit.effect` から同じ形
/// ([PlusEditEffectSpec])で読む(plusedit_plugins.dart)。
enum PlusEditEffectKind { transform, pixel, shape }

/// ホストに組み込んだシェーダー((A) の画面効果の部品)。`shaders/plusedit_<name>.frag`。
enum PlusEditShader { edge, noise, chromatic, vignette }

/// パラメーターの宣言。
@immutable
class PlusEditParamSpec {
  const PlusEditParamSpec(this.name, {required this.label, this.min = 0, this.max = 1, this.value = 0, this.integer = false, this.toggle = false, this.typedLimit, this.onLabel, this.offLabel, this.onLeft = false, this.button = false, this.when, this.px, this.shownInPixels = false});
  final String name;

  /// 切り替えのスイッチ(0 / 1。例: 色を RGB で指定、D-749)。スライダーでなくスイッチで出し、変化させない。
  final bool toggle;

  /// スイッチの両側の名前 (D-757、ユーザー指定 2026-11-29「『RGB {スイッチ} HSV』(無効な方は薄く表示)」): 1 のときの名前と
  /// 0 のときの名前。[onLeft] なら 1 の名前が左(スイッチを左に倒すと 1)。無ければ [label] の 1 行のスイッチ。
  final Map<String, String>? onLabel;
  final Map<String, String>? offLabel;
  final bool onLeft;

  /// スイッチでなくボタン(押すたびに 0 / 1。例: 縦横比の固定〔鍵のアイコン〕、D-757)。[toggle] と合わせて使う。
  final bool button;

  /// 画面の大きさを基準にした値 (D-781、ユーザー指定 2026-11-30「既存の画面幅基準系(最大値が 1.0 系)を px 単位に」): 持つ値は
  /// 今まで通り割合のまま、見せる / 打つときだけ画面(素材の動画)の画素にする。`w` = 幅に対する割合、`h` = 高さ、`short` = 短い辺、
  /// `short1080` = 短い辺 1080 のときの画素(インフィル)。null = 画面に依らない値。
  final String? px;

  /// [inPixels] で作った、画素で見せる宣言か(値は画素。持つ値へは [pxFactor] で割る)。
  final bool shownInPixels;

  /// [canvas](画面の大きさ、画素)で、持つ値 → 見せる画素の倍率。画面に依らない値は 1。
  double pxFactor(Size canvas) => switch (px) {
        'w' => canvas.width,
        'h' => canvas.height,
        'short' => canvas.shortestSide,
        'short1080' => canvas.shortestSide / 1080,
        _ => 1,
      };

  /// 画素で見せる宣言(範囲・既定値を [canvas] の画素に、整数)。画面に依らない値はそのまま。[px] は残す(値の換算に使う)。
  PlusEditParamSpec inPixels(Size canvas) {
    final k = pxFactor(canvas);
    if (px == null || k == 1 || shownInPixels) return this;
    final pxLabel = {for (final e in label.entries) e.key: '${e.value} (px)'};
    return PlusEditParamSpec(name, label: pxLabel, min: (min * k).roundToDouble(), max: (max * k).roundToDouble(), value: value * k, integer: true, typedLimit: typedLimit == null ? null : typedLimit! * k, when: when, px: px, shownInPixels: true);
  }

  /// 出す条件 (D-757): ほかのパラメーターの値(丸めた整数)がすべてこの通りのときだけ出す。null = いつも。
  final Map<String, int>? when;

  /// [values] の今の値で、このパラメーターを出すか。
  bool visibleWith(double Function(String name) values) => when == null || when!.entries.every((e) => values(e.key).round() == e.value);

  /// 手で打つとスライダーの範囲を超えられる上限(±、0.1 刻み。int16 ÷ 10 = 3276.7、D-749)。null = スライダーの範囲まで。
  final double? typedLimit;

  /// 表示の名前(各言語、無ければ [name])。
  final Map<String, String> label;
  final double min;
  final double max;
  final double value;
  final bool integer;

  String labelFor(String lang) => label[lang] ?? label['ja'] ?? label['en'] ?? name;

  static String _of(Map<String, String> m, String lang) => m[lang] ?? m['ja'] ?? m['en'] ?? '';
  String? onLabelFor(String lang) => onLabel == null ? null : _of(onLabel!, lang);
  String? offLabelFor(String lang) => offLabel == null ? null : _of(offLabel!, lang);
}

/// 効果の宣言(組み込み / プラグイン)。
@immutable
class PlusEditEffectSpec {
  const PlusEditEffectSpec({required this.id, required this.kind, required this.label, this.params = const [], this.shaders = const [], this.pluginId, this.wasmPixels = false, this.groupOnly = false});

  /// グループ制御だけに付ける効果(移動・色域オーバーライド、D-750)。
  final bool groupOnly;

  /// 組み込み = `rotate3d` など、プラグイン = `plugin:<プラグインの id>/<効果の id>`。
  final String id;
  final PlusEditEffectKind kind;
  final Map<String, String> label;
  final List<PlusEditParamSpec> params;

  /// (A) 画面効果: 重ねる組み込みのシェーダー(上から順)。パラメーターは同じ名前で渡す。
  final List<PlusEditShader> shaders;

  /// プラグインの効果なら、そのプラグイン。
  final String? pluginId;

  /// (B) 画面効果: wasm の `exedit.pixels` でフレームの RGBA を加工する(書き出しだけ)。
  final bool wasmPixels;

  String labelFor(String lang) => label[lang] ?? label['ja'] ?? label['en'] ?? id;

  PlusEditParamSpec? param(String name) => params.where((p) => p.name == name).firstOrNull;
}

Map<String, String> _l(String ja, String en) => {'ja': ja, 'en': en};

/// 組み込みの効果。
final plusEditBuiltinEffects = <PlusEditEffectSpec>[
  PlusEditEffectSpec(id: 'rotate3d', kind: PlusEditEffectKind.transform, label: _l('3D 回転', '3D rotate'), params: [
    PlusEditParamSpec('rx', label: _l('X 軸(度)', 'X (deg)'), min: -360, max: 360),
    PlusEditParamSpec('ry', label: _l('Y 軸(度)', 'Y (deg)'), min: -360, max: 360),
    PlusEditParamSpec('rz', label: _l('Z 軸(度)', 'Z (deg)'), min: -360, max: 360),
    PlusEditParamSpec('perspective', label: _l('遠近', 'Perspective'), min: 0, max: 1, value: 0.4),
  ]),
  PlusEditEffectSpec(id: 'edge', kind: PlusEditEffectKind.pixel, label: _l('エッジ抽出', 'Edge detect'), shaders: const [PlusEditShader.edge], params: [
    PlusEditParamSpec('strength', label: _l('強さ', 'Strength'), value: 1),
    PlusEditParamSpec('threshold', label: _l('しきい値', 'Threshold'), value: 0.1),
    PlusEditParamSpec('mix', label: _l('元の絵と混ぜる', 'Mix with source'), value: 0),
  ]),
  PlusEditEffectSpec(id: 'noise', kind: PlusEditEffectKind.pixel, label: _l('ノイズ', 'Noise'), shaders: const [PlusEditShader.noise], params: [
    PlusEditParamSpec('amount', label: _l('量', 'Amount'), value: 0.3),
    PlusEditParamSpec('size', label: _l('粒の大きさ', 'Grain size'), min: 1, max: 16, value: 2, integer: true),
    PlusEditParamSpec('mono', label: _l('白黒', 'Monochrome'), value: 1, integer: true),
  ]),
  PlusEditEffectSpec(id: 'chromatic', kind: PlusEditEffectKind.pixel, label: _l('色収差', 'Chromatic aberration'), shaders: const [PlusEditShader.chromatic], params: [
    PlusEditParamSpec('simple', label: _l('簡易制御', 'Simple controls'), toggle: true, value: 1),
    PlusEditParamSpec('angle', label: _l('角度 (°)', 'Angle (°)'), min: -180, max: 180, integer: true, when: const {'simple': 1}),
    PlusEditParamSpec('distance', label: _l('ズレ幅', 'Offset distance'), max: 0.15, value: 0.012, px: 'short', when: const {'simple': 1}),
    for (final (key, ja, en, initialX) in [('r', '赤', 'Red', 0.012), ('g', '緑', 'Green', 0.0), ('b', '青', 'Blue', -0.012)]) ...[
      PlusEditParamSpec('${key}x', label: _l('$ja X', '$en X'), min: -0.15, max: 0.15, value: initialX, px: 'short', when: const {'simple': 0}),
      PlusEditParamSpec('${key}y', label: _l('$ja Y', '$en Y'), min: -0.15, max: 0.15, px: 'short', when: const {'simple': 0}),
    ],
  ]),
  PlusEditEffectSpec(id: 'vignette', kind: PlusEditEffectKind.pixel, label: _l('ビネット', 'Vignette'), shaders: const [PlusEditShader.vignette], params: [
    PlusEditParamSpec('strength', label: _l('強さ', 'Strength'), value: 0.55),
    PlusEditParamSpec('radius', label: _l('範囲', 'Radius'), value: 0.55),
    PlusEditParamSpec('softness', label: _l('ぼかし', 'Softness'), value: 0.4),
  ]),
  // 図形(扇形・角丸ドーナツ・多角形・多角星・3D、D-749)は plusedit_shapes.dart。
  ...plusEditShapeSpecs,
  ...plusEditAudioShapeSpecs,
  // グループ制御の効果 (D-750、ユーザー指定 2026-11-28): 配下のオブジェクトをまとめて動かす / 色を変える。
  PlusEditEffectSpec(id: 'groupMove', kind: PlusEditEffectKind.transform, groupOnly: true, label: _l('移動', 'Move'), params: [
    PlusEditParamSpec('dx', label: _l('X 方向', 'X'), min: -1, max: 1, px: 'w'),
    PlusEditParamSpec('dy', label: _l('Y 方向', 'Y'), min: -1, max: 1, px: 'h'),
  ]),
  PlusEditEffectSpec(id: 'colorOverride', kind: PlusEditEffectKind.pixel, groupOnly: true, label: _l('色域オーバーライド', 'Color override'), params: [
    PlusEditParamSpec('or', label: _l('上書きの色 R', 'Override R'), max: 255, value: 255, integer: true),
    PlusEditParamSpec('og', label: _l('上書きの色 G', 'Override G'), max: 255, value: 255, integer: true),
    PlusEditParamSpec('ob', label: _l('上書きの色 B', 'Override B'), max: 255, value: 255, integer: true),
    PlusEditParamSpec('otransparency', label: _l('上書きの色の透明度', 'Override transparency'), value: 0),
    PlusEditParamSpec('maxR', label: _l('最大色域 R', 'Max gamut R'), max: 255, value: 255, integer: true),
    PlusEditParamSpec('maxG', label: _l('最大色域 G', 'Max gamut G'), max: 255, value: 255, integer: true),
    PlusEditParamSpec('maxB', label: _l('最大色域 B', 'Max gamut B'), max: 255, value: 255, integer: true),
    PlusEditParamSpec('groupTransparency', label: _l('グループの透明度', 'Group transparency'), value: 0),
  ]),
];

/// 組み込みのカーブ(トランジションのサンプル: 直線移動・加速度移動・イージング)。プラグインのカーブは表(0〜1 を等分した値)で持つ。
const plusEditBuiltinCurves = <String>['linear', 'accel', 'decel', 'easeIn', 'easeOut', 'easeInOut'];

/// カーブ [curve] の進み [t](0〜1)での値(0〜1)。[tables] はプラグインのカーブ(id → 等分の値)。知らなければ直線。
double plusEditCurve(String curve, double t, {Map<String, List<double>> tables = const {}}) {
  final x = t.clamp(0.0, 1.0);
  switch (curve) {
    case 'linear':
      return x;
    case 'accel': // 加速度移動(だんだん速く)
      return x * x;
    case 'decel': // だんだん遅く
      return 1 - (1 - x) * (1 - x);
    case 'easeIn':
      return x * x * x;
    case 'easeOut':
      final y = 1 - x;
      return 1 - y * y * y;
    case 'easeInOut':
      return x < 0.5 ? 4 * x * x * x : 1 - math.pow(-2 * x + 2, 3) / 2;
  }
  final table = tables[curve];
  if (table == null || table.length < 2) return x;
  final pos = x * (table.length - 1);
  final i = pos.floor().clamp(0, table.length - 2);
  final f = pos - i;
  return table[i] * (1 - f) + table[i + 1] * f;
}

/// 3D 回転の行列(中心まわり)。[size] = 回すものの大きさ、角度は度、[perspective] = 0〜1(遠近の強さ)。
Matrix4 plusEditRotate3d(Size size, {double rx = 0, double ry = 0, double rz = 0, double perspective = 0.4}) {
  const deg = math.pi / 180;
  final m = Matrix4.identity()..setEntry(3, 2, perspective.clamp(0, 1) * 0.0025);
  return Matrix4.translationValues(size.width / 2, size.height / 2, 0)
    ..multiply(m)
    ..rotateX(rx * deg)
    ..rotateY(ry * deg)
    ..rotateZ(rz * deg)
    ..translateByDouble(-size.width / 2, -size.height / 2, 0, 1);
}

/// 色域オーバーライド (D-750): 既定(真っ白・透明度 0・最大色域 255・グループの透明度 0)では何も変えない。
/// チャンネルごと = 元の色 × 上書きの色(透明度ぶん薄める、白なら変わらない)× 最大色域 / 255、不透明度 = 1 − グループの透明度。
/// 色の行列(4×5、[ColorFilter.matrix] の形)。
List<double> plusEditColorOverrideMatrix(Map<String, double> p) {
  final strength = 1 - (p['otransparency'] ?? 0).clamp(0.0, 1.0);
  double ch(String o, String max) => (1 + ((p[o] ?? 255).clamp(0, 255) / 255 - 1) * strength) * (p[max] ?? 255).clamp(0, 255) / 255;
  final alpha = 1 - (p['groupTransparency'] ?? 0).clamp(0.0, 1.0);
  return [
    ch('or', 'maxR'), 0, 0, 0, 0,
    0, ch('og', 'maxG'), 0, 0, 0,
    0, 0, ch('ob', 'maxB'), 0, 0,
    0, 0, 0, alpha, 0,
  ];
}

