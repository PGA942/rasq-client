import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/painting.dart' show HSVColor;

import 'plusedit_audio.dart' show PlusEditAudioFrame, plusEditIsAudioShape, plusEditPaintAudioShape;
import 'plusedit_effects.dart' show PlusEditEffectKind, PlusEditEffectSpec, PlusEditParamSpec;

/// **組み込みの図形** (D-749、ユーザー指定 2026-11-28)。図形のオブジェクトの中身(配下の最初の図形の効果)。
///
/// - 2D: 扇形 / 角丸ドーナツ / 多角形 / 多角星。**インフィル**(塗りの厚み、画素)は 0 で描かない、増やすと外側の輪郭から
///   内へ太る(扇形だけは円弧から中心へ)。最大 2048 で塗りつぶし。
/// - 3D: 円柱 / 多角柱 / 円錐 / 多角星の柱。軸の向き(X / Y / Z の角度)・光源の位置(X / Y / Z)・光の強さ・光源の色で陰を付ける。
/// - 色: 3 つのスライダー(`c1`〜`c3`、光源は `lc1`〜`lc3`)を、`colorMode` のスイッチで HSV(色相 0〜360・彩度 / 明度 0〜100)か
///   RGB(0〜255)に割り当てる。
/// - 角度などは手で打てばスライダーの範囲を超えられる(int16 ÷ 10 = ±3276.7、0.1 刻み、[PlusEditParamSpec.typedLimit])。
///
/// 画素の値(インフィル)は、短い辺 1080 の画面のときの画素(画面の大きさに合わせて縮める)。
const plusEditShapeIds = ['fan', 'donut', 'polygon', 'star', 'cylinder3d', 'prism3d', 'cone3d', 'star3d', 'tetra3d', 'cube3d', 'octa3d', 'dodeca3d', 'icosa3d', 'sphere3d'];

/// 多面体と球 (D-782、ユーザー指定 2026-11-30「多面立体 / 球の追加」): 正四面体・立方体・正八面体・正十二面体・正二十面体・球。
const plusEditMeshShapeIds = {'tetra3d', 'cube3d', 'octa3d', 'dodeca3d', 'icosa3d', 'sphere3d'};

/// 手で打てる角度の上限(int16 ÷ 10)。
const plusEditTypedAngleLimit = 3276.7;

/// インフィルの最大(これで塗りつぶし)。
const plusEditInfillMax = 2048.0;

/// 色の 3 つ組(本体と光源)。
const plusEditColorTriples = [
  ['c1', 'c2', 'c3'],
  ['lc1', 'lc2', 'lc3'],
];

Map<String, String> _l(String ja, String en) => {'ja': ja, 'en': en};

PlusEditParamSpec _p(String name, String ja, String en, {double min = 0, double max = 1, double value = 0, bool integer = false, double? typed, String? px}) =>
    PlusEditParamSpec(name, label: _l(ja, en), min: min, max: max, value: value, integer: integer, typedLimit: typed, px: px);

List<PlusEditParamSpec> _common({bool infill = true, Map<String, int>? radiusWhen}) => [
      PlusEditParamSpec('radius', label: _l('半径', 'Radius'), value: 0.35, when: radiusWhen, px: 'short'),
      _p('rotation', '向き(度)', 'Direction (deg)', min: -180, max: 180, value: -90, typed: plusEditTypedAngleLimit),
      if (infill) _p('infill', 'インフィル(塗りの厚み)', 'Infill (thickness)', max: plusEditInfillMax, value: plusEditInfillMax, px: 'short1080'),
      _p('cx', '中心 X', 'Center X', value: 0.5, px: 'w'),
      _p('cy', '中心 Y', 'Center Y', value: 0.5, px: 'h'),
    ];

List<PlusEditParamSpec> _color({String prefix = 'c', double h = 200, double s = 75, double v = 95, bool toggle = true}) => [
      // 「RGB {スイッチ} HSV」(D-757): 左に倒すと RGB(1)、右で HSV(0)。
      if (toggle) const PlusEditParamSpec('colorMode', label: {'ja': '色の指定', 'en': 'Color'}, max: 1, integer: true, toggle: true, onLabel: {'ja': 'RGB', 'en': 'RGB'}, offLabel: {'ja': 'HSV', 'en': 'HSV'}, onLeft: true),
      _p('${prefix}1', prefix == 'c' ? '色相' : '光源の色相', prefix == 'c' ? 'Hue' : 'Light hue', max: 360, value: h),
      _p('${prefix}2', prefix == 'c' ? '彩度' : '光源の彩度', prefix == 'c' ? 'Saturation' : 'Light saturation', max: 100, value: s),
      _p('${prefix}3', prefix == 'c' ? '明度' : '光源の明度', prefix == 'c' ? 'Value' : 'Light value', max: 100, value: v),
    ];

List<PlusEditParamSpec> _threeD({bool depth = true}) => [
      if (depth) _p('depth', '奥行き', 'Depth', max: 2, value: 0.6),
      _p('ax', '軸 X(度)', 'Axis X (deg)', min: -180, max: 180, value: 55, typed: plusEditTypedAngleLimit),
      _p('ay', '軸 Y(度)', 'Axis Y (deg)', min: -180, max: 180, value: -25, typed: plusEditTypedAngleLimit),
      _p('az', '軸 Z(度)', 'Axis Z (deg)', min: -180, max: 180, value: 0, typed: plusEditTypedAngleLimit),
      _p('lx', '光源 X', 'Light X', min: -2, max: 2, value: -0.6),
      _p('ly', '光源 Y', 'Light Y', min: -2, max: 2, value: -0.8),
      _p('lz', '光源 Z', 'Light Z', min: -2, max: 2, value: 1.2),
      _p('light', 'ライティング(光の強さ)', 'Lighting', max: 2, value: 1),
      ..._color(prefix: 'lc', h: 0, s: 0, v: 100, toggle: false),
    ];

PlusEditParamSpec _sides(String ja, String en, double v) => _p('sides', ja, en, min: 3, max: 64, value: v, integer: true);
PlusEditParamSpec _inner(double v) => _p('innerRadius', '内側の半径(半径に対する割合)', 'Inner radius (ratio)', value: v);
PlusEditParamSpec _corner() => _p('cornerRadius', '角の丸み', 'Corner radius', value: 0);
/// 図形の大きさ (D-757 → D-766、ユーザー指定 2026-11-29「高さ / 横幅の指定・比率固定(これのみボタン)、トグルスイッチで縦横比 +
/// 今の半径システムに」「縦横比 / 幅と高さは全ての図形に」): `sizeMode` が 0 なら横幅・高さ(短い辺に対する割合)と縦横比の
/// 固定のボタン、1 なら縦横比(横 ÷ 縦)と半径。多角形以外は、半径で描いたものを横と縦に伸ばす。
List<PlusEditParamSpec> _shapeSize() => const [
      PlusEditParamSpec('sizeMode', label: {'ja': '大きさの指定', 'en': 'Size'}, max: 1, integer: true, toggle: true, onLabel: {'ja': '縦横比 + 半径', 'en': 'Aspect + radius'}, offLabel: {'ja': '横幅 / 高さ', 'en': 'Width / height'}),
      PlusEditParamSpec('width', label: {'ja': '横幅', 'en': 'Width'}, max: 2, value: 0.7, when: {'sizeMode': 0}, px: 'short'),
      PlusEditParamSpec('height', label: {'ja': '高さ', 'en': 'Height'}, max: 2, value: 0.7, when: {'sizeMode': 0}, px: 'short'),
      PlusEditParamSpec('aspectLock', label: {'ja': '比率を固定', 'en': 'Lock ratio'}, max: 1, integer: true, toggle: true, button: true, when: {'sizeMode': 0}),
      PlusEditParamSpec('aspect', label: {'ja': '縦横比(横 ÷ 縦)', 'en': 'Aspect (W / H)'}, min: 0.1, max: 10, value: 1, when: {'sizeMode': 1}),
    ];

/// 図形の横と縦の半径(画素)。
(double, double) plusEditShapeRadii(Map<String, double> p, double short) {
  if ((p['sizeMode'] ?? 0) < 0.5) return ((p['width'] ?? 0.7) * short / 2, (p['height'] ?? 0.7) * short / 2);
  final r = (p['radius'] ?? 0.35) * short;
  final a = (p['aspect'] ?? 1).clamp(0.01, 100.0);
  return a >= 1 ? (r, r / a) : (r * a, r);
}

/// 大きさ(横幅 / 高さ ⇄ 縦横比 + 半径)と、向き・インフィル・中心 (D-766)。
List<PlusEditParamSpec> _sized({bool infill = true}) => [..._shapeSize(), ..._common(infill: infill, radiusWhen: const {'sizeMode': 1})];

PlusEditParamSpec _angle() => _p('angle', '開く角度(度)', 'Open angle (deg)', max: 360, value: 90, typed: plusEditTypedAngleLimit);

/// 組み込みの図形の宣言。
final plusEditShapeSpecs = <PlusEditEffectSpec>[
  PlusEditEffectSpec(id: 'fan', kind: PlusEditEffectKind.shape, label: _l('扇形', 'Fan'), params: [_angle(), ..._sized(), ..._color()]),
  PlusEditEffectSpec(id: 'donut', kind: PlusEditEffectKind.shape, label: _l('角丸ドーナツ', 'Rounded donut'), params: [_angle(), _inner(0.55), _corner(), ..._sized(), ..._color()]),
  PlusEditEffectSpec(id: 'polygon', kind: PlusEditEffectKind.shape, label: _l('多角形', 'Polygon'), params: [_sides('角の数', 'Corners', 6), _corner(), ..._sized(), ..._color()]),
  PlusEditEffectSpec(id: 'star', kind: PlusEditEffectKind.shape, label: _l('多角星', 'Star'), params: [_sides('角の数', 'Points', 5), _inner(0.5), _corner(), ..._sized(), ..._color()]),
  PlusEditEffectSpec(id: 'cylinder3d', kind: PlusEditEffectKind.shape, label: _l('3D 円柱', '3D cylinder'), params: [..._sized(infill: false), ..._color(), ..._threeD()]),
  PlusEditEffectSpec(id: 'prism3d', kind: PlusEditEffectKind.shape, label: _l('3D 多角形', '3D polygon'), params: [_sides('角の数', 'Corners', 6), _corner(), ..._sized(infill: false), ..._color(), ..._threeD()]),
  PlusEditEffectSpec(id: 'cone3d', kind: PlusEditEffectKind.shape, label: _l('3D 円錐', '3D cone'), params: [..._sized(infill: false), ..._color(), ..._threeD()]),
  PlusEditEffectSpec(id: 'star3d', kind: PlusEditEffectKind.shape, label: _l('3D 多角星', '3D star'), params: [_sides('角の数', 'Points', 5), _inner(0.5), _corner(), ..._sized(infill: false), ..._color(), ..._threeD()]),
  // 多面体と球 (D-782): 押し出しでなく、本物の立体(奥行きは無い。大きさ = 外接球の半径)。
  PlusEditEffectSpec(id: 'tetra3d', kind: PlusEditEffectKind.shape, label: _l('正四面体', 'Tetrahedron'), params: [..._sized(infill: false), ..._color(), ..._threeD(depth: false)]),
  PlusEditEffectSpec(id: 'cube3d', kind: PlusEditEffectKind.shape, label: _l('立方体', 'Cube'), params: [..._sized(infill: false), ..._color(), ..._threeD(depth: false)]),
  PlusEditEffectSpec(id: 'octa3d', kind: PlusEditEffectKind.shape, label: _l('正八面体', 'Octahedron'), params: [..._sized(infill: false), ..._color(), ..._threeD(depth: false)]),
  PlusEditEffectSpec(id: 'dodeca3d', kind: PlusEditEffectKind.shape, label: _l('正十二面体', 'Dodecahedron'), params: [..._sized(infill: false), ..._color(), ..._threeD(depth: false)]),
  PlusEditEffectSpec(id: 'icosa3d', kind: PlusEditEffectKind.shape, label: _l('正二十面体', 'Icosahedron'), params: [..._sized(infill: false), ..._color(), ..._threeD(depth: false)]),
  PlusEditEffectSpec(id: 'sphere3d', kind: PlusEditEffectKind.shape, label: _l('球', 'Sphere'), params: [..._sized(infill: false), ..._color(), ..._threeD(depth: false)]),
];

/// 色(`colorMode` が 1 なら RGB 0〜255、それ以外は HSV: 色相 0〜360・彩度 / 明度 0〜100)。
Color plusEditColorOf(Map<String, double> p, {String prefix = 'c', Color fallback = const Color(0xFF3FA9F5)}) {
  final a = p['${prefix}1'], b = p['${prefix}2'], c = p['${prefix}3'];
  if (a == null || b == null || c == null) return fallback;
  if ((p['colorMode'] ?? 0) >= 0.5) {
    int ch(double v) => v.round().clamp(0, 255);
    return Color.fromARGB(255, ch(a), ch(b), ch(c));
  }
  return HSVColor.fromAHSV(1, (a % 360 + 360) % 360, (b / 100).clamp(0.0, 1.0), (c / 100).clamp(0.0, 1.0)).toColor();
}

/// HSV(色相 0〜360・彩度 / 明度 0〜100)⇄ RGB(0〜255)の 3 つ組の変換(スイッチを切り替えたとき、D-749)。
(double, double, double) plusEditHsvToRgb(double h, double s, double v) {
  final c = HSVColor.fromAHSV(1, (h % 360 + 360) % 360, (s / 100).clamp(0.0, 1.0), (v / 100).clamp(0.0, 1.0)).toColor();
  return ((c.r * 255).roundToDouble(), (c.g * 255).roundToDouble(), (c.b * 255).roundToDouble());
}

(double, double, double) plusEditRgbToHsv(double r, double g, double b) {
  int ch(double v) => v.round().clamp(0, 255);
  final h = HSVColor.fromColor(Color.fromARGB(255, ch(r), ch(g), ch(b)));
  double one(double v) => (v * 10).roundToDouble() / 10;
  return (one(h.hue), one(h.saturation * 100), one(h.value * 100));
}

/// RGB で指定しているときのスライダー(色相などの代わり)。
PlusEditParamSpec plusEditRgbSpecFor(PlusEditParamSpec ps) {
  final i = int.tryParse(ps.name.substring(ps.name.length - 1)) ?? 1;
  final light = ps.name.startsWith('lc');
  final names = light ? const ['光源の赤 R', '光源の緑 G', '光源の青 B'] : const ['赤 R', '緑 G', '青 B'];
  final en = light ? const ['Light red', 'Light green', 'Light blue'] : const ['Red', 'Green', 'Blue'];
  return PlusEditParamSpec(ps.name, label: {'ja': names[i - 1], 'en': en[i - 1]}, max: 255, value: 255, integer: true);
}

/// 図形 [id] を描く。[size] = 画面の大きさ、[p] = パラメーター(宣言の既定値で埋めたもの)。
/// [audio] = その時刻の音(音声のオブジェクト D-947 だけが使う)。
void plusEditPaintShape(String id, Canvas canvas, Size size, Map<String, double> p, {PlusEditAudioFrame? audio}) {
  if (plusEditIsAudioShape(id)) return plusEditPaintAudioShape(id, canvas, size, p, plusEditColorOf(p), audio);
  final short = math.min(size.width, size.height);
  final (rx, ry) = plusEditShapeRadii(p, short);
  final r = math.max(rx, ry);
  if (r <= 0) return;
  final c = Offset((p['cx'] ?? 0.5) * size.width, (p['cy'] ?? 0.5) * size.height);
  final rot = (p['rotation'] ?? -90) * math.pi / 180;
  final color = plusEditColorOf(p);
  final infill = (p['infill'] ?? plusEditInfillMax).clamp(0.0, plusEditInfillMax) * short / 1080;
  final corner = (p['cornerRadius'] ?? 0).clamp(0.0, 1.0);
  // 多角形以外 (D-766): 半径 r で描いたものを、中心のまわりに横 rx / 縦 ry へ伸ばす。
  final stretch = id != 'polygon' && (rx - ry).abs() > 1e-6;
  if (stretch) {
    canvas
      ..save()
      ..translate(c.dx, c.dy)
      ..scale(rx / r, ry / r)
      ..translate(-c.dx, -c.dy);
  }
  switch (id) {
    case 'fan':
      _paintFan(canvas, c, r, rot, (p['angle'] ?? 90) * math.pi / 180, infill, color);
    case 'donut':
      final sweep = (p['angle'] ?? 90) * math.pi / 180;
      final ri = (p['innerRadius'] ?? 0.55).clamp(0.0, 0.98) * r;
      final outline = _donutPath(c, r, ri, rot, sweep, corner * (r - ri) / 2);
      _paintInfill(canvas, outline, infill, color);
    case 'polygon':
      final pts = [for (final q in _polygon(Offset.zero, 1, (p['sides'] ?? 6).round().clamp(3, 360), rot)) c + Offset(q.dx * rx, q.dy * ry)];
      _paintInfill(canvas, plusEditRoundedPolygon(pts, corner * math.min(rx, ry) * 0.5), infill, color);
    case 'star':
      final pts = _star(c, r, (p['innerRadius'] ?? 0.5).clamp(0.0, 1.0) * r, (p['sides'] ?? 5).round().clamp(3, 360), rot);
      _paintInfill(canvas, plusEditRoundedPolygon(pts, corner * r * 0.25), infill, color);
    case 'cylinder3d' || 'prism3d' || 'cone3d' || 'star3d':
      final base = switch (id) {
        'prism3d' => _roundedOutline(_polygon(Offset.zero, 1, (p['sides'] ?? 6).round().clamp(3, 360), rot), corner * 0.5),
        'star3d' => _roundedOutline(_star(Offset.zero, 1, (p['innerRadius'] ?? 0.5).clamp(0.0, 1.0), (p['sides'] ?? 5).round().clamp(3, 360), rot), corner * 0.25),
        _ => _polygon(Offset.zero, 1, 48, rot),
      };
      _paint3d(canvas, c, r, base, p, color, cone: id == 'cone3d');
    case 'tetra3d' || 'cube3d' || 'octa3d' || 'dodeca3d' || 'icosa3d' || 'sphere3d':
      final mesh = plusEditMesh(id);
      _paint3dFaces(canvas, c, r, [for (final f in mesh.faces) [for (final i in f) _V(mesh.vertices[i].x, mesh.vertices[i].y, mesh.vertices[i].z)]], p, color);
  }
  if (stretch) canvas.restore();
}

// ── 2D ───────────────────────────────────────────────────────────

/// 扇形: インフィルは円弧から中心へ(0 = 描かない、半径以上 = 扇形を塗る)。360 度なら円 / 輪。
void _paintFan(Canvas canvas, Offset c, double r, double rot, double sweep, double infill, Color color) {
  if (infill <= 0 || sweep == 0) return;
  final paint = Paint()
    ..color = color
    ..isAntiAlias = true;
  final ri = math.max(0.0, r - infill);
  final full = sweep.abs() >= 2 * math.pi - 1e-6;
  final outer = Rect.fromCircle(center: c, radius: r);
  final Path path;
  if (full) {
    path = Path()
      ..fillType = PathFillType.evenOdd
      ..addOval(outer);
    if (ri > 0) path.addOval(Rect.fromCircle(center: c, radius: ri));
  } else {
    final start = rot - sweep / 2;
    path = Path();
    if (ri <= 0) {
      path
        ..moveTo(c.dx, c.dy)
        ..arcTo(outer, start, sweep, false);
    } else {
      path
        ..arcTo(outer, start, sweep, true)
        ..arcTo(Rect.fromCircle(center: c, radius: ri), start + sweep, -sweep, false);
    }
    path.close();
  }
  canvas.drawPath(path, paint);
}

/// 外側の輪郭から内へ [infill] の厚みで塗る(0 = 描かない)。輪郭で切り抜いて、太さ 2 倍の線を引く。
void _paintInfill(Canvas canvas, Path outline, double infill, Color color) {
  if (infill <= 0) return;
  final bounds = outline.getBounds();
  final paint = Paint()
    ..color = color
    ..isAntiAlias = true;
  if (infill * 2 >= bounds.shortestSide) {
    canvas.drawPath(outline, paint);
    return;
  }
  canvas.save();
  canvas.clipPath(outline);
  canvas.drawPath(
    outline,
    paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = infill * 2
      ..strokeJoin = StrokeJoin.round,
  );
  canvas.restore();
}

List<Offset> _polygon(Offset c, double r, int n, double rot) => [
      for (var i = 0; i < n; i++) c + Offset(math.cos(rot + 2 * math.pi * i / n), math.sin(rot + 2 * math.pi * i / n)) * r,
    ];

List<Offset> _star(Offset c, double r, double ri, int n, double rot) => [
      for (var i = 0; i < n * 2; i++) c + Offset(math.cos(rot + math.pi * i / n), math.sin(rot + math.pi * i / n)) * (i.isEven ? r : ri),
    ];

/// ドーナツ(開く角度つき)の輪郭。360 度なら 2 つの円(角は無い)。それ以外は弧を細かく分けた多角形の 4 つの角を丸める。
Path _donutPath(Offset c, double r, double ri, double rot, double sweep, double corner) {
  if (sweep.abs() >= 2 * math.pi - 1e-6) {
    return Path()
      ..fillType = PathFillType.evenOdd
      ..addOval(Rect.fromCircle(center: c, radius: r))
      ..addOval(Rect.fromCircle(center: c, radius: ri));
  }
  final start = rot - sweep / 2;
  final steps = math.max(8, (sweep.abs() / (math.pi / 64)).ceil());
  final pts = <Offset>[
    for (var i = 0; i <= steps; i++) c + Offset(math.cos(start + sweep * i / steps), math.sin(start + sweep * i / steps)) * r,
    for (var i = steps; i >= 0; i--) c + Offset(math.cos(start + sweep * i / steps), math.sin(start + sweep * i / steps)) * ri,
  ];
  return plusEditRoundedPolygon(pts, corner);
}

/// 角を半径 [radius] で丸めた多角形(細かく分けた弧のように、ほぼ真っ直ぐな角はほとんど丸まらない)。
Path plusEditRoundedPolygon(List<Offset> pts, double radius) {
  final path = Path();
  final n = pts.length;
  if (n < 3) return path;
  if (radius <= 0) return path..addPolygon(pts, true);
  final corners = <(Offset, Offset, double, bool)>[];
  for (var i = 0; i < n; i++) {
    final p = pts[i], a = pts[(i - 1 + n) % n], b = pts[(i + 1) % n];
    final va = a - p, vb = b - p;
    final la = va.distance, lb = vb.distance;
    if (la < 1e-9 || lb < 1e-9) {
      corners.add((p, p, 0, true));
      continue;
    }
    final ua = va / la, ub = vb / lb;
    final cos = (ua.dx * ub.dx + ua.dy * ub.dy).clamp(-1.0, 1.0);
    final theta = math.acos(cos);
    final t = math.tan(theta / 2);
    if (t < 1e-6 || theta > math.pi - 1e-3) {
      corners.add((p, p, 0, true));
      continue;
    }
    var d = radius / t;
    d = math.min(d, math.min(la, lb) / 2);
    final rr = d * t;
    final cross = ua.dx * ub.dy - ua.dy * ub.dx;
    corners.add((p + ua * d, p + ub * d, rr, cross < 0));
  }
  path.moveTo(corners.first.$2.dx, corners.first.$2.dy);
  for (var i = 1; i <= n; i++) {
    final (inP, outP, rr, cw) = corners[i % n];
    path.lineTo(inP.dx, inP.dy);
    if (rr > 0) {
      path.arcToPoint(outP, radius: Radius.circular(rr), clockwise: cw);
    }
  }
  return path..close();
}

/// 丸めた輪郭を、3D の底面用に細かい点にする。
List<Offset> _roundedOutline(List<Offset> pts, double radius) {
  if (radius <= 0) return pts;
  final metric = plusEditRoundedPolygon(pts, radius).computeMetrics().firstOrNull;
  if (metric == null) return pts;
  const n = 96;
  return [for (var i = 0; i < n; i++) metric.getTangentForOffset(metric.length * i / n)!.position];
}

// ── 3D ───────────────────────────────────────────────────────────

class _V {
  const _V(this.x, this.y, this.z);
  final double x, y, z;
  _V operator -(_V o) => _V(x - o.x, y - o.y, z - o.z);
  _V cross(_V o) => _V(y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x);
  double dot(_V o) => x * o.x + y * o.y + z * o.z;
  _V get unit {
    final l = math.sqrt(x * x + y * y + z * z);
    return l < 1e-12 ? this : _V(x / l, y / l, z / l);
  }
}

/// 底面 [base](半径 1 の単位の輪郭)を奥行きで押し出した柱(円錐なら頂点へ)を、軸の向きで回して透視で描く。
/// 面ごとの明るさ = 環境光 0.25 + 光の強さ × max(0, 法線・光源の向き) × 光源の色。奥から順に描く(裏の面は描かない)。
void _paint3d(Canvas canvas, Offset c, double r, List<Offset> base, Map<String, double> p, Color color, {bool cone = false}) {
  if (base.length < 3) return;
  final h = (p['depth'] ?? 0.6).clamp(0.0, 4.0);
  const deg = math.pi / 180;
  final ax = (p['ax'] ?? 55) * deg, ay = (p['ay'] ?? -25) * deg, az = (p['az'] ?? 0) * deg;
  _V rotate(_V v) {
    // Z → X → Y の順に回す。
    var x = v.x * math.cos(az) - v.y * math.sin(az), y = v.x * math.sin(az) + v.y * math.cos(az), z = v.z;
    final y2 = y * math.cos(ax) - z * math.sin(ax), z2 = y * math.sin(ax) + z * math.cos(ax);
    y = y2;
    z = z2;
    final x2 = x * math.cos(ay) + z * math.sin(ay), z3 = -x * math.sin(ay) + z * math.cos(ay);
    return _V(x2, y, z3);
  }

  final bottom = [for (final o in base) rotate(_V(o.dx, o.dy, -h / 2))];
  final top = cone ? <_V>[] : [for (final o in base) rotate(_V(o.dx, o.dy, h / 2))];
  final apex = rotate(_V(0, 0, h / 2));
  const camera = 5.0; // 半径の 5 倍の所から見る(遠近)
  Offset project(_V v) {
    final s = camera / (camera - v.z);
    return c + Offset(v.x * s, v.y * s) * r;
  }

  final light = _V(p['lx'] ?? -0.6, p['ly'] ?? -0.8, p['lz'] ?? 1.2).unit;
  final strength = (p['light'] ?? 1).clamp(0.0, 4.0);
  final lc = plusEditColorOf(p, prefix: 'lc', fallback: const Color(0xFFFFFFFF));
  Color shade(_V normal) {
    final d = math.max(0.0, normal.dot(light));
    double ch(double base, double l) => (base * (0.25 + strength * d * l)).clamp(0.0, 1.0);
    return Color.from(alpha: 1, red: ch(color.r, lc.r), green: ch(color.g, lc.g), blue: ch(color.b, lc.b));
  }

  final faces = <(List<_V>, _V)>[];
  final n = base.length;
  // 面の向き(外向きの法線)。底面の並びの向きに合わせて、面積の符号で外向きにそろえる。
  var area = 0.0;
  for (var i = 0; i < n; i++) {
    final a = base[i], b = base[(i + 1) % n];
    area += a.dx * b.dy - b.dx * a.dy;
  }
  final ccw = area > 0;
  _V normalOf(List<_V> f) {
    final nn = (f[1] - f[0]).cross(f[2] - f[0]).unit;
    return nn;
  }

  for (var i = 0; i < n; i++) {
    final j = (i + 1) % n;
    final quad = cone ? [bottom[i], bottom[j], apex] : [bottom[i], bottom[j], top[j], top[i]];
    var nn = normalOf(quad);
    if (!ccw) nn = _V(-nn.x, -nn.y, -nn.z);
    faces.add((quad, nn));
  }
  // 底と天井の向きは軸そのもの(星のようにへこんだ輪郭では、角 3 つから出すと逆になることがある)。
  faces.add((bottom.reversed.toList(), rotate(const _V(0, 0, -1))));
  if (!cone) faces.add((top, rotate(const _V(0, 0, 1))));
  // 見える面(カメラの方を向く)だけ、奥から。
  final visible = [for (final f in faces) if (f.$2.z > -1e-6) f]..sort((a, b) => _avgZ(a.$1).compareTo(_avgZ(b.$1)));
  for (final (pts, nn) in visible) {
    final paint = Paint()
      ..color = shade(nn)
      ..isAntiAlias = true;
    final path = Path()..addPolygon([for (final v in pts) project(v)], true);
    canvas.drawPath(path, paint);
    // 面のつなぎ目の隙間を埋める。
    canvas.drawPath(
      path,
      Paint()
        ..color = paint.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.6
        ..isAntiAlias = true,
    );
  }
}

double _avgZ(List<_V> pts) => pts.fold(0.0, (a, v) => a + v.z) / pts.length;

// ── 多面体と球 (D-782) ────────────────────────────────────────────

/// 立体の頂点(外接球の半径 1)と面(頂点の番号、外から見て並んだ順)。
typedef PlusEditMesh = ({List<({double x, double y, double z})> vertices, List<List<int>> faces});

final _meshes = <String, PlusEditMesh>{};

/// 図形 [id] の立体(一度作ったら使い回す)。
PlusEditMesh plusEditMesh(String id) => _meshes.putIfAbsent(id, () {
      final m = switch (id) {
        'tetra3d' => _byEdges(const [_V(1, 1, 1), _V(1, -1, -1), _V(-1, 1, -1), _V(-1, -1, 1)]),
        'octa3d' => _octa(),
        'cube3d' => _dual(_octa()),
        'icosa3d' => _icosa(),
        'dodeca3d' => _dual(_icosa()),
        _ => _sphere(32, 16),
      };
      return (vertices: [for (final v in m.$1) (x: v.x, y: v.y, z: v.z)], faces: m.$2);
    });

typedef _Mesh = (List<_V>, List<List<int>>);

_Mesh _octa() => _byEdges(const [_V(1, 0, 0), _V(-1, 0, 0), _V(0, 1, 0), _V(0, -1, 0), _V(0, 0, 1), _V(0, 0, -1)]);

_Mesh _icosa() {
  final g = (1 + math.sqrt(5)) / 2;
  return _byEdges([
    for (final a in const [-1.0, 1.0])
      for (final b in const [-1.0, 1.0]) ...[_V(0, a, b * g), _V(a, b * g, 0), _V(b * g, 0, a)],
  ]);
}

/// 三角の面の立体: 頂点を外接球にのせ、いちばん短い辺の長さで結ばれた 3 つ組を面に(正四面体・正八面体・正二十面体)。
_Mesh _byEdges(List<_V> raw) {
  final v = [for (final x in raw) x.unit];
  var edge = double.infinity;
  for (var i = 0; i < v.length; i++) {
    for (var j = i + 1; j < v.length; j++) {
      edge = math.min(edge, _len(v[i] - v[j]));
    }
  }
  bool near(int a, int b) => (_len(v[a] - v[b]) - edge).abs() < edge * 1e-3;
  final faces = <List<int>>[];
  for (var i = 0; i < v.length; i++) {
    for (var j = i + 1; j < v.length; j++) {
      if (!near(i, j)) continue;
      for (var k = j + 1; k < v.length; k++) {
        if (near(i, k) && near(j, k)) faces.add(_outward(v, [i, j, k]));
      }
    }
  }
  return (v, faces);
}

/// 双対: 面の中心を頂点に、元の頂点のまわりの面を 1 つの面に(正八面体 → 立方体、正二十面体 → 正十二面体)。
_Mesh _dual(_Mesh m) {
  final (v, faces) = m;
  final centers = [
    for (final f in faces) _V(f.fold(0.0, (a, i) => a + v[i].x), f.fold(0.0, (a, i) => a + v[i].y), f.fold(0.0, (a, i) => a + v[i].z)).unit,
  ];
  final out = <List<int>>[];
  for (var i = 0; i < v.length; i++) {
    final around = [for (var f = 0; f < faces.length; f++) if (faces[f].contains(i)) f];
    out.add(_outward(centers, _angular(centers, around, v[i])));
  }
  return (centers, out);
}

/// 球: 緯度 [rings] × 経度 [segments] の四角(両極は三角)。
_Mesh _sphere(int segments, int rings) {
  final v = <_V>[];
  for (var r = 0; r <= rings; r++) {
    final t = math.pi * r / rings;
    for (var s = 0; s < segments; s++) {
      final ph = 2 * math.pi * s / segments;
      v.add(_V(math.sin(t) * math.cos(ph), math.cos(t), math.sin(t) * math.sin(ph)));
    }
  }
  int at(int r, int s) => r * segments + s % segments;
  final faces = <List<int>>[
    for (var r = 0; r < rings; r++)
      for (var s = 0; s < segments; s++) _outward(v, [at(r, s), at(r, s + 1), at(r + 1, s + 1), at(r + 1, s)]),
  ];
  return (v, faces);
}

double _len(_V a) => math.sqrt(a.dot(a));

/// [ids] を、[axis] のまわりに角度の順に並べる。
List<int> _angular(List<_V> v, List<int> ids, _V axis) {
  final n = axis.unit;
  final ref = (n.x.abs() < 0.9 ? const _V(1, 0, 0) : const _V(0, 1, 0)).cross(n).unit;
  final ref2 = n.cross(ref);
  double ang(int i) => math.atan2(v[i].dot(ref2), v[i].dot(ref));
  return [...ids]..sort((a, b) => ang(a).compareTo(ang(b)));
}

/// 外から見て反時計回り(法線が外向き)になるように並べ直す。
List<int> _outward(List<_V> v, List<int> f) {
  final c = _V(f.fold(0.0, (a, i) => a + v[i].x), f.fold(0.0, (a, i) => a + v[i].y), f.fold(0.0, (a, i) => a + v[i].z));
  final ordered = f.length > 3 ? _angular(v, f, c) : f;
  final nn = (v[ordered[1]] - v[ordered[0]]).cross(v[ordered[2]] - v[ordered[0]]);
  return nn.dot(c) >= 0 ? ordered : ordered.reversed.toList();
}

/// 立体の面([faces] = 頂点の並び、外接球の半径 1)を、軸の向きで回して透視で描く(陰の付け方・見える面の選び方は [_paint3d] と同じ。
/// 法線は面の中心の向き = 中心から外向き)。
void _paint3dFaces(Canvas canvas, Offset c, double r, List<List<_V>> faces, Map<String, double> p, Color color) {
  const deg = math.pi / 180;
  final ax = (p['ax'] ?? 55) * deg, ay = (p['ay'] ?? -25) * deg, az = (p['az'] ?? 0) * deg;
  _V rotate(_V v) {
    var x = v.x * math.cos(az) - v.y * math.sin(az), y = v.x * math.sin(az) + v.y * math.cos(az), z = v.z;
    final y2 = y * math.cos(ax) - z * math.sin(ax), z2 = y * math.sin(ax) + z * math.cos(ax);
    y = y2;
    z = z2;
    final x2 = x * math.cos(ay) + z * math.sin(ay), z3 = -x * math.sin(ay) + z * math.cos(ay);
    return _V(x2, y, z3);
  }

  const camera = 5.0;
  Offset project(_V v) {
    final s = camera / (camera - v.z);
    return c + Offset(v.x * s, v.y * s) * r;
  }

  final light = _V(p['lx'] ?? -0.6, p['ly'] ?? -0.8, p['lz'] ?? 1.2).unit;
  final strength = (p['light'] ?? 1).clamp(0.0, 4.0);
  final lc = plusEditColorOf(p, prefix: 'lc', fallback: const Color(0xFFFFFFFF));
  Color shade(_V normal) {
    final d = math.max(0.0, normal.dot(light));
    double ch(double base, double l) => (base * (0.25 + strength * d * l)).clamp(0.0, 1.0);
    return Color.from(alpha: 1, red: ch(color.r, lc.r), green: ch(color.g, lc.g), blue: ch(color.b, lc.b));
  }

  final turned = [
    for (final f in faces)
      () {
        final pts = [for (final v in f) rotate(v)];
        final ctr = _V(pts.fold(0.0, (a, v) => a + v.x), pts.fold(0.0, (a, v) => a + v.y), pts.fold(0.0, (a, v) => a + v.z)).unit;
        return (pts, ctr);
      }(),
  ];
  final visible = [for (final f in turned) if (f.$2.z > -1e-6) f]..sort((a, b) => _avgZ(a.$1).compareTo(_avgZ(b.$1)));
  for (final (pts, nn) in visible) {
    final paint = Paint()
      ..color = shade(nn)
      ..isAntiAlias = true;
    final path = Path()..addPolygon([for (final v in pts) project(v)], true);
    canvas.drawPath(path, paint);
    canvas.drawPath(
      path,
      Paint()
        ..color = paint.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.6
        ..isAntiAlias = true,
    );
  }
}
