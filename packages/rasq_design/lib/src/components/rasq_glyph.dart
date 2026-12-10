import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../tokens/colors.dart';

/// RASQ 独自のアイコン (ユーザーの手描きの下絵 2026-12-10)。Material の仮のアイコンの置き換え。
/// 24×24 の升目に、いくつかの領域(閉じた形)で描く(領域どうしの境目が仕切りの線になる)。色と大きさは [IconTheme] に従う([Icon] と同じ使い方)。
enum RasqGlyph { home, notify, dm, bookmark, calendar, lists, plugin, settings, help, plusEdit, automation }

class RasqGlyphIcon extends StatelessWidget {
  const RasqGlyphIcon(this.glyph, {super.key, this.size, this.color, this.selected = false, this.semanticLabel});

  final RasqGlyph glyph;
  final double? size;

  /// 線の色(選ばれていないとき)。
  final Color? color;

  /// 選ばれている(下のタブなど): 線を消し、仕切られた領域ごとにグラデーションで塗る(領域の間はすき間で分ける)。
  final bool selected;
  final String? semanticLabel;

  /// 領域ごとのグラデーション(領域の順に使い、足りなければ繰り返す)。ブランドの色から。
  static const palette = <List<Color>>[
    [RasqColors.main, RasqColors.sub],
    [RasqColors.accent, RasqColors.salmon],
    [RasqColors.lightBlue, RasqColors.sub],
    [RasqColors.yellow, RasqColors.accent],
    [RasqColors.pink, RasqColors.lightBlue],
    [RasqColors.sub, RasqColors.navy],
  ];

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final s = size ?? theme.size ?? 24;
    final c = color ?? theme.color ?? Theme.of(context).colorScheme.onSurface;
    return Semantics(
      label: semanticLabel,
      excludeSemantics: semanticLabel == null,
      child: SizedBox.square(
        dimension: s,
        child: CustomPaint(painter: _GlyphPainter(glyph, c, selected)),
      ),
    );
  }
}

/// 1 つのアイコンの形。
/// - [regions]: 閉じた領域。後のものが前のものの上に重なる(下を隠す)。選ばれていると、ここだけを塗る。
/// - [cuts]: 開いた線(カレンダーの「1」など)。選ばれていないと線、選ばれていると塗りから抜く。
/// - [solid]: 開いた線のまま塗る部品(十字・葉の軸)。選ばれていると太い線をグラデーションで。
class _Shape {
  _Shape({this.regions = const [], this.cuts = const [], this.solid = const []});
  final List<Path> regions;
  final List<Path> cuts;
  final List<Path> solid;
}

Path _poly(List<Offset> pts, {bool close = true}) {
  final p = Path()..moveTo(pts.first.dx, pts.first.dy);
  for (final o in pts.skip(1)) {
    p.lineTo(o.dx, o.dy);
  }
  if (close) p.close();
  return p;
}

Path _quad(Offset a, Offset c, Offset b) => Path()
  ..moveTo(a.dx, a.dy)
  ..quadraticBezierTo(c.dx, c.dy, b.dx, b.dy);

/// (cx, cy) を中心に deg 度回して s 倍する行列(画面の向きで正 = 時計回り)。
Float64List _about(double cx, double cy, double deg, [double s = 1]) {
  final r = deg * math.pi / 180;
  final m = Matrix4.identity()
    ..translateByDouble(cx, cy, 0, 1)
    ..rotateZ(r)
    ..scaleByDouble(s, s, 1, 1)
    ..translateByDouble(-cx, -cy, 0, 1);
  return m.storage;
}

_Shape _shapeOf(RasqGlyph glyph) {
  switch (glyph) {
    case RasqGlyph.home:
      // 五角形の家。下の辺は 3 等分して真ん中が戸口の切り欠き。左の軒から戸口へ弧、右の 3 分の 1 の左下から上の頂点へ弧。
      const eave = Offset(4, 10), apex = Offset(12, 3), door = Offset(12, 15.5), foot = Offset(14.67, 20);
      const cl = Offset(9.2, 10.4), cr = Offset(19, 10.5);
      return _Shape(regions: [
        Path()
          ..moveTo(eave.dx, eave.dy)
          ..quadraticBezierTo(cl.dx, cl.dy, door.dx, door.dy)
          ..lineTo(9.33, 20)
          ..lineTo(4, 20)
          ..close(),
        Path()
          ..moveTo(eave.dx, eave.dy)
          ..lineTo(apex.dx, apex.dy)
          ..quadraticBezierTo(cr.dx, cr.dy, foot.dx, foot.dy)
          ..lineTo(door.dx, door.dy)
          ..quadraticBezierTo(cl.dx, cl.dy, eave.dx, eave.dy)
          ..close(),
        Path()
          ..moveTo(apex.dx, apex.dy)
          ..lineTo(20, 10)
          ..lineTo(20, 20)
          ..lineTo(foot.dx, foot.dy)
          ..quadraticBezierTo(cr.dx, cr.dy, apex.dx, apex.dy)
          ..close(),
      ]);
    case RasqGlyph.notify:
      // 鐘: 線はすべて上へ膨らむ弧。外側は深い放物線、下も上へ膨らむ弧、左下から右側の中ほどへの弧。
      // 全体を反時計回りに傾け、左の辺を縦に近づける。
      const p0 = Offset(4, 17), c = Offset(12, -11), p1 = Offset(20, 17), ci = Offset(9.5, 10.5), cb = Offset(12, 13.5);
      const t = 0.85;
      final mid = p0 * ((1 - t) * (1 - t)) + c * (2 * t * (1 - t)) + p1 * (t * t);
      final c1 = Offset.lerp(p0, c, t)!, c2 = Offset.lerp(c, p1, t)!;
      final m = _about(12, 12, -24, 0.92);
      return _Shape(regions: [
        (Path()
              ..moveTo(p0.dx, p0.dy)
              ..quadraticBezierTo(c1.dx, c1.dy, mid.dx, mid.dy)
              ..quadraticBezierTo(ci.dx, ci.dy, p0.dx, p0.dy)
              ..close())
            .transform(m),
        (Path()
              ..moveTo(mid.dx, mid.dy)
              ..quadraticBezierTo(c2.dx, c2.dy, p1.dx, p1.dy)
              ..quadraticBezierTo(cb.dx, cb.dy, p0.dx, p0.dy)
              ..quadraticBezierTo(ci.dx, ci.dy, mid.dx, mid.dy)
              ..close())
            .transform(m),
        (Path()..addOval(Rect.fromCircle(center: const Offset(12, 19.8), radius: 2))).transform(m),
      ]);
    case RasqGlyph.dm:
      // 封筒: 左の縁と底、左上から右下への折り返し、右半分は放物線の蓋(てっぺんは左の三角の高さに揃える)。
      const a = Offset(3.5, 6.5), b = Offset(20.5, 18);
      final onDiag = Offset(11.5, a.dy + (11.5 - a.dx) * (b.dy - a.dy) / (b.dx - a.dx));
      return _Shape(regions: [
        _poly(const [a, Offset(3.5, 18), b]),
        Path()
          ..moveTo(b.dx, b.dy)
          ..quadraticBezierTo(19.5, -1.2, onDiag.dx, onDiag.dy)
          ..close(),
      ]);
    case RasqGlyph.bookmark:
      // 左は縦、右は上へ強く膨らむ放物線、下は内側へ切れ込む(左右非対称の ↑)。左上から切れ込みの奥まで 1 本の直線。
      return _Shape(regions: [
        _poly(const [Offset(7, 3.5), Offset(12.5, 15.6), Offset(7, 20.5)]),
        Path()
          ..moveTo(7, 3.5)
          ..quadraticBezierTo(19.5, 1.2, 18, 19)
          ..lineTo(12.5, 15.6)
          ..close(),
      ]);
    case RasqGlyph.calendar:
      // めくりの紙: 上の綴じ輪、左下の三角、右下の折れ、真ん中に小さな「1」。
      return _Shape(
        regions: [
          _poly(const [Offset(6, 6), Offset(19, 6), Offset(19, 17), Offset(16, 20), Offset(6, 20)]),
          _poly(const [Offset(6, 13), Offset(3, 20), Offset(6, 20)]),
          _poly(const [Offset(16, 20), Offset(16, 17), Offset(19, 17)]),
          Path()..addOval(Rect.fromCircle(center: const Offset(12.5, 3.6), radius: 1.4)),
        ],
        cuts: [_poly(const [Offset(11.2, 10.8), Offset(12.8, 9.6), Offset(12.8, 16)], close: false)],
      );
    case RasqGlyph.lists:
      // 中をくり抜いた涙の滴。先は下の四芒のきらめき(上下に潰した形)の後ろに隠れ、くり抜きの先がきらめきの上の先に来る。
      return _Shape(regions: [
        Path()
          ..fillType = PathFillType.evenOdd
          ..moveTo(12, 19.5)
          ..cubicTo(3.5, 12, 4, 2, 12, 2)
          ..cubicTo(20, 2, 20.5, 12, 12, 19.5)
          ..close()
          ..moveTo(12, 15.6)
          ..cubicTo(7.3, 11.5, 7.6, 5.2, 12, 5.2)
          ..cubicTo(16.4, 5.2, 16.7, 11.5, 12, 15.6)
          ..close(),
        Path()
          ..moveTo(12, 15.6)
          ..quadraticBezierTo(13, 18.2, 19.5, 19)
          ..quadraticBezierTo(13, 19.8, 12, 22.4)
          ..quadraticBezierTo(11, 19.8, 4.5, 19)
          ..quadraticBezierTo(11, 18.2, 12, 15.6)
          ..close(),
      ]);
    case RasqGlyph.plugin:
      // 前のカスタムプラグインのアイコン(β.1.11 の dashboard_customize)に倣う: 3 つの四角と十字。
      return _Shape(
        regions: [
          for (final o in const [Offset(3.5, 3.5), Offset(13.5, 3.5), Offset(3.5, 13.5)])
            Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(o.dx, o.dy, 7, 7), const Radius.circular(1))),
        ],
        solid: [
          Path()
            ..moveTo(17, 13.5)
            ..lineTo(17, 20.5)
            ..moveTo(13.5, 17)
            ..lineTo(20.5, 17),
        ],
      );
    case RasqGlyph.settings:
      // 45 度傾けた四芒星と、その中の四角(菱形)。上下左右に小さな三角。
      Offset at(double r, double deg) => Offset(12 + r * math.cos(deg * math.pi / 180), 12 + r * math.sin(deg * math.pi / 180));
      return _Shape(regions: [
        _poly([for (var k = 0; k < 8; k++) at(k.isEven ? 8.0 : 3.6, -45 + 45.0 * k)]),
        _poly([at(3.6, 0), at(3.6, 90), at(3.6, 180), at(3.6, 270)]),
        for (final deg in const [-90.0, 0.0, 90.0, 180.0]) _poly([at(10.8, deg), at(8.6, deg - 10), at(8.6, deg + 10)]),
      ]);
    case RasqGlyph.help:
      // 〈 i 〉: 六角形を小さな六角形でくり抜いた枠の、左右の角の欠片を括弧に、中に「i」(点と輪郭の「1」)。
      const c = Offset(12, 12);
      const outerR = 10.5, innerR = 8.0;
      Offset vtx(double r, int k) => c + Offset(r * math.cos(k * math.pi / 3), r * math.sin(k * math.pi / 3));
      // 辺 k(頂点 k と k+1 の間)の上、頂点 k から割合 f の点。外の辺の点と、それに垂直な内の辺の点。
      Offset onOuter(int k, double f) => Offset.lerp(vtx(outerR, k), vtx(outerR, k + 1), f)!;
      Offset onInner(int k, double f) {
        final n = (k * 60 + 30) * math.pi / 180;
        final depth = (outerR - innerR) * math.cos(math.pi / 6);
        return onOuter(k, f) - Offset(math.cos(n), math.sin(n)) * depth;
      }

      // 右の角 (頂点 0): 右上の辺 (k = 5) と右下の辺 (k = 0)。左の角 (頂点 3): 辺 2 と辺 3。角から長めに取る。
      const near = 0.26, far = 0.74;
      return _Shape(regions: [
        _poly([onOuter(5, near), vtx(outerR, 0), onOuter(0, far), onInner(0, far), vtx(innerR, 0), onInner(5, near)]),
        _poly([onOuter(2, near), vtx(outerR, 3), onOuter(3, far), onInner(3, far), vtx(innerR, 3), onInner(2, near)]),
        Path()..addOval(Rect.fromCircle(center: const Offset(12.6, 4.7), radius: 1.6)),
        _poly(const [Offset(11.9, 8), Offset(13.9, 8), Offset(13.9, 19), Offset(11.4, 19), Offset(11.4, 11.9), Offset(9.7, 12.9), Offset(8.9, 11)]),
      ]);
    case RasqGlyph.plusEdit:
      // 左上の L 字の枠と、右下の直角三角形。
      return _Shape(regions: [
        _poly(const [Offset(3.5, 4), Offset(18, 4), Offset(18, 7.5), Offset(7, 7.5), Offset(7, 15.5), Offset(3.5, 15.5)]),
        _poly(const [Offset(11.5, 20), Offset(20.5, 20), Offset(20.5, 12.5)]),
      ]);
    case RasqGlyph.automation:
      // マクロ: 左上に横向きの長方形、右下に縦向きの長方形、左下に斜め下へ開くイチョウの葉。
      // 葉は、根元 (0, 0) から上へ広がる扇(上の縁の真ん中に切れ込み、下に軸)を回して置く。
      Offset fan(double r, double deg) => Offset(r * math.sin(deg * math.pi / 180), -r * math.cos(deg * math.pi / 180));
      const r = 8.0;
      final o = const Offset(0, -1.5);
      final leaf = Path()..moveTo(o.dx, o.dy);
      leaf.lineTo(fan(r, -55).dx, fan(r, -55).dy + o.dy);
      leaf.arcTo(Rect.fromCircle(center: o, radius: r), (-90 - 55) * math.pi / 180, 50 * math.pi / 180, false);
      leaf.lineTo(0, o.dy - r + 3);
      leaf.lineTo(fan(r, 5).dx, fan(r, 5).dy + o.dy);
      leaf.arcTo(Rect.fromCircle(center: o, radius: r), (-90 + 5) * math.pi / 180, 50 * math.pi / 180, false);
      leaf.close();
      final m = (Matrix4.identity()
            ..translateByDouble(12.5, 11.5, 0, 1)
            ..rotateZ(-135 * math.pi / 180))
          .storage;
      return _Shape(
        regions: [
          _poly(const [Offset(3, 3), Offset(14, 3), Offset(14, 6.5), Offset(3, 6.5)]),
          _poly(const [Offset(16.5, 10), Offset(20, 10), Offset(20, 21), Offset(16.5, 21)]),
          leaf.transform(m),
        ],
        solid: [_quad(o, const Offset(0, 0), const Offset(0, 1.5)).transform(m)],
      );
  }
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.glyph, this.color, this.selected);

  final RasqGlyph glyph;
  final Color color;
  final bool selected;

  static const _full = Rect.fromLTWH(-2, -2, 28, 28);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final shape = _shapeOf(glyph);
    Paint stroke(double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final clearFill = Paint()..blendMode = BlendMode.clear;

    canvas.saveLayer(_full, Paint());
    if (!selected) {
      // 線だけ。後の領域は、前の領域の線のうち自分の内側に入るものを隠す(涙の滴の先など)。
      final line = stroke(1.5)..color = color;
      for (final r in shape.regions) {
        canvas.drawPath(r, clearFill);
        canvas.drawPath(r, line);
      }
      for (final p in [...shape.cuts, ...shape.solid]) {
        canvas.drawPath(p, line);
      }
    } else {
      // 線を消し、領域ごとにグラデーション。領域の間は、縁を細く抜いたすき間で分ける。
      Shader shader(int i, Rect b) {
        final colors = RasqGlyphIcon.palette[i % RasqGlyphIcon.palette.length];
        return LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight).createShader(b);
      }

      for (var i = 0; i < shape.regions.length; i++) {
        final r = shape.regions[i];
        canvas.drawPath(r, Paint()..shader = shader(i, r.getBounds()));
      }
      for (var i = 0; i < shape.solid.length; i++) {
        final p = shape.solid[i];
        canvas.drawPath(p, stroke(2.6)..shader = shader(shape.regions.length + i, p.getBounds().inflate(1.3)));
      }
      final gap = stroke(0.6)..blendMode = BlendMode.clear;
      for (final r in shape.regions) {
        canvas.drawPath(r, gap);
      }
      final cut = stroke(1.6)..blendMode = BlendMode.clear;
      for (final p in shape.cuts) {
        canvas.drawPath(p, cut);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlyphPainter old) => old.glyph != glyph || old.color != color || old.selected != selected;
}
