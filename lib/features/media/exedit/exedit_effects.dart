import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show HSVColor;
import 'package:flutter/rendering.dart' show Matrix4;

/// **ExE プラグイン(効果)** (D-715、設計 docs/EXEDIT_PLUGINS_2026-11-27.md、ユーザー決定 2026-11-27「A をメインで、B の口も」)。
///
/// 種類:
/// - **カーブ**(トランジション): パラメーターの変化のしかた。0〜1 の進み → 0〜1 の値。
/// - **変形**(3D 回転): 時刻とパラメーター → 4×4 の行列。
/// - **画面効果**(エッジ抽出・ノイズ): (A) ホストに組み込んだシェーダー([ExEditShader])を、パラメーターつきで並べる。
///   (B) wasm でフレームごとに RGBA を加工する口(書き出しだけ)。
/// - **図形**(扇形): 時刻とパラメーター → 描く命令。図形のオブジェクトの中身になる。
///
/// 組み込みの効果は下の [exEditBuiltinEffects]。プラグインの効果はマニフェストの `exedit.effect` から同じ形
/// ([ExEditEffectSpec])で読む(exedit_plugins.dart)。
enum ExEditEffectKind { transform, pixel, shape }

/// ホストに組み込んだシェーダー((A) の画面効果の部品)。`shaders/exedit_<name>.frag`。
enum ExEditShader { edge, noise }

/// パラメーターの宣言。
@immutable
class ExEditParamSpec {
  const ExEditParamSpec(this.name, {required this.label, this.min = 0, this.max = 1, this.value = 0, this.integer = false});
  final String name;

  /// 表示の名前(各言語、無ければ [name])。
  final Map<String, String> label;
  final double min;
  final double max;
  final double value;
  final bool integer;

  String labelFor(String lang) => label[lang] ?? label['ja'] ?? label['en'] ?? name;
}

/// 効果の宣言(組み込み / プラグイン)。
@immutable
class ExEditEffectSpec {
  const ExEditEffectSpec({required this.id, required this.kind, required this.label, this.params = const [], this.shaders = const [], this.pluginId, this.wasmPixels = false});

  /// 組み込み = `rotate3d` など、プラグイン = `plugin:<プラグインの id>/<効果の id>`。
  final String id;
  final ExEditEffectKind kind;
  final Map<String, String> label;
  final List<ExEditParamSpec> params;

  /// (A) 画面効果: 重ねる組み込みのシェーダー(上から順)。パラメーターは同じ名前で渡す。
  final List<ExEditShader> shaders;

  /// プラグインの効果なら、そのプラグイン。
  final String? pluginId;

  /// (B) 画面効果: wasm の `exedit.pixels` でフレームの RGBA を加工する(書き出しだけ)。
  final bool wasmPixels;

  String labelFor(String lang) => label[lang] ?? label['ja'] ?? label['en'] ?? id;

  ExEditParamSpec? param(String name) => params.where((p) => p.name == name).firstOrNull;
}

Map<String, String> _l(String ja, String en) => {'ja': ja, 'en': en};

/// 組み込みの効果(サンプルの 3D 回転・エッジ抽出・ノイズ・扇形)。
final exEditBuiltinEffects = <ExEditEffectSpec>[
  ExEditEffectSpec(id: 'rotate3d', kind: ExEditEffectKind.transform, label: _l('3D 回転', '3D rotate'), params: [
    ExEditParamSpec('rx', label: _l('X 軸(度)', 'X (deg)'), min: -360, max: 360),
    ExEditParamSpec('ry', label: _l('Y 軸(度)', 'Y (deg)'), min: -360, max: 360),
    ExEditParamSpec('rz', label: _l('Z 軸(度)', 'Z (deg)'), min: -360, max: 360),
    ExEditParamSpec('perspective', label: _l('遠近', 'Perspective'), min: 0, max: 1, value: 0.4),
  ]),
  ExEditEffectSpec(id: 'edge', kind: ExEditEffectKind.pixel, label: _l('エッジ抽出', 'Edge detect'), shaders: const [ExEditShader.edge], params: [
    ExEditParamSpec('strength', label: _l('強さ', 'Strength'), value: 1),
    ExEditParamSpec('threshold', label: _l('しきい値', 'Threshold'), value: 0.1),
    ExEditParamSpec('mix', label: _l('元の絵と混ぜる', 'Mix with source'), value: 0),
  ]),
  ExEditEffectSpec(id: 'noise', kind: ExEditEffectKind.pixel, label: _l('ノイズ', 'Noise'), shaders: const [ExEditShader.noise], params: [
    ExEditParamSpec('amount', label: _l('量', 'Amount'), value: 0.3),
    ExEditParamSpec('size', label: _l('粒の大きさ', 'Grain size'), min: 1, max: 16, value: 2, integer: true),
    ExEditParamSpec('mono', label: _l('白黒', 'Monochrome'), value: 1, integer: true),
  ]),
  ExEditEffectSpec(id: 'fan', kind: ExEditEffectKind.shape, label: _l('扇形', 'Fan'), params: [
    ExEditParamSpec('radius', label: _l('半径', 'Radius'), min: 0, max: 1, value: 0.35),
    ExEditParamSpec('angle', label: _l('開く角度(度)', 'Open angle (deg)'), min: 0, max: 360, value: 90),
    ExEditParamSpec('rotation', label: _l('向き(度)', 'Direction (deg)'), min: -180, max: 180, value: -90),
    ExEditParamSpec('lineWidth', label: _l('線の太さ(0 = 塗る)', 'Line width (0 = fill)'), min: 0, max: 80, value: 0),
    ExEditParamSpec('hue', label: _l('色相', 'Hue'), min: 0, max: 360, value: 200),
    ExEditParamSpec('cx', label: _l('中心 X', 'Center X'), min: 0, max: 1, value: 0.5),
    ExEditParamSpec('cy', label: _l('中心 Y', 'Center Y'), min: 0, max: 1, value: 0.5),
  ]),
];

/// 組み込みのカーブ(トランジションのサンプル: 直線移動・加速度移動・イージング)。プラグインのカーブは表(0〜1 を等分した値)で持つ。
const exEditBuiltinCurves = <String>['linear', 'accel', 'decel', 'easeIn', 'easeOut', 'easeInOut'];

/// カーブ [curve] の進み [t](0〜1)での値(0〜1)。[tables] はプラグインのカーブ(id → 等分の値)。知らなければ直線。
double exEditCurve(String curve, double t, {Map<String, List<double>> tables = const {}}) {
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
Matrix4 exEditRotate3d(Size size, {double rx = 0, double ry = 0, double rz = 0, double perspective = 0.4}) {
  const deg = math.pi / 180;
  final m = Matrix4.identity()..setEntry(3, 2, perspective.clamp(0, 1) * 0.0025);
  return Matrix4.translationValues(size.width / 2, size.height / 2, 0)
    ..multiply(m)
    ..rotateX(rx * deg)
    ..rotateY(ry * deg)
    ..rotateZ(rz * deg)
    ..translateByDouble(-size.width / 2, -size.height / 2, 0, 1);
}

/// 扇形を描く(図形のオブジェクトの中身)。[size] = 画面の大きさ、パラメーターは [exEditBuiltinEffects] の `fan`。
void exEditPaintFan(Canvas canvas, Size size, Map<String, double> p) {
  final r = (p['radius'] ?? 0.35) * math.min(size.width, size.height);
  final c = Offset((p['cx'] ?? 0.5) * size.width, (p['cy'] ?? 0.5) * size.height);
  final sweep = (p['angle'] ?? 90).clamp(0, 360) * math.pi / 180;
  final start = (p['rotation'] ?? -90) * math.pi / 180 - sweep / 2;
  final line = p['lineWidth'] ?? 0;
  final color = HSVColor.fromAHSV(1, ((p['hue'] ?? 200) % 360 + 360) % 360, 0.75, 0.95).toColor();
  final paint = Paint()
    ..color = color
    ..isAntiAlias = true
    ..style = line > 0 ? PaintingStyle.stroke : PaintingStyle.fill
    ..strokeWidth = line
    ..strokeJoin = StrokeJoin.round;
  // 360 度は円(arcTo は 1 周ちょうどだと何も描かない)。
  final full = sweep >= 2 * math.pi - 1e-6;
  final path = full
      ? (Path()..addOval(Rect.fromCircle(center: c, radius: r)))
      : (Path()
        ..moveTo(c.dx, c.dy)
        ..arcTo(Rect.fromCircle(center: c, radius: r), start, sweep, false)
        ..close());
  canvas.drawPath(path, paint);
}
