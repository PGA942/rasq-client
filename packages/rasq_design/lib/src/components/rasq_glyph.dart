import 'dart:math' as math;

import 'package:flutter/material.dart';

/// RASQ 独自のアイコン (ユーザーの手描きの下絵 2026-12-10)。Material の仮のアイコンの置き換え。
/// 24×24 の升目に線で描く。色と大きさは [IconTheme] に従う([Icon] と同じ使い方)。
enum RasqGlyph { home, notify, dm, bookmark, calendar, lists, plugin, settings, help, plusEdit, automation }

class RasqGlyphIcon extends StatelessWidget {
  const RasqGlyphIcon(this.glyph, {super.key, this.size, this.color, this.selected = false, this.semanticLabel});

  final RasqGlyph glyph;
  final double? size;
  final Color? color;

  /// 選ばれている(下のタブなど): 線を太くし、面を薄く塗る。
  final bool selected;
  final String? semanticLabel;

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

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.glyph, this.color, this.selected);

  final RasqGlyph glyph;
  final Color color;
  final bool selected;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = selected ? 2.0 : 1.5
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final fill = Paint()
      ..color = color.withValues(alpha: selected ? 0.22 : 0)
      ..style = PaintingStyle.fill;
    void shape(Path p) {
      if (selected) canvas.drawPath(p, fill);
      canvas.drawPath(p, line);
    }

    Path poly(List<Offset> pts, {bool close = true}) {
      final p = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (final o in pts.skip(1)) {
        p.lineTo(o.dx, o.dy);
      }
      if (close) p.close();
      return p;
    }

    switch (glyph) {
      case RasqGlyph.home:
        // 五角形の家。下の辺は 3 等分して真ん中が戸口の切り欠き。左の軒から戸口へ斜めの線、
        // 右の 3 分の 1 の左下から上の頂点へ弧。
        shape(poly(const [Offset(4, 10), Offset(12, 3), Offset(20, 10), Offset(20, 20), Offset(14.67, 20), Offset(12, 15.5), Offset(9.33, 20), Offset(4, 20)]));
        canvas.drawLine(const Offset(4, 10), const Offset(12, 15.5), line);
        canvas.drawPath(Path()
          ..moveTo(14.67, 20)
          ..quadraticBezierTo(19, 10.5, 12, 3), line);
      case RasqGlyph.notify:
        // 鐘: 外側は深い放物線、下は弧。左下から放物線の右側の中ほどへ線。下に小さな丸。
        shape(Path()
          ..moveTo(4, 17)
          ..quadraticBezierTo(12, -11, 20, 17)
          ..quadraticBezierTo(12, 20, 4, 17)
          ..close());
        canvas.drawLine(const Offset(4, 17), const Offset(17.6, 10), line);
        canvas.drawCircle(const Offset(12, 21), 1.4, line);
      case RasqGlyph.dm:
        // 封筒: 左の縁と底、左上から右下への折り返し、右半分は放物線の蓋。
        shape(Path()
          ..moveTo(3.5, 6.5)
          ..lineTo(3.5, 18)
          ..lineTo(20.5, 18)
          ..quadraticBezierTo(22, 6.6, 11.5, 11.2)
          ..close());
        canvas.drawLine(const Offset(3.5, 6.5), const Offset(20.5, 18), line);
      case RasqGlyph.bookmark:
        // 左は縦、右は弧、下は内側へ切れ込む(左右非対称の ↑)。切れ込みの奥は、左上から引いた線の延長の上。
        shape(Path()
          ..moveTo(7, 3.5)
          ..quadraticBezierTo(18, 5, 18, 19)
          ..lineTo(12.5, 15.6)
          ..lineTo(7, 20.5)
          ..close());
        canvas.drawLine(const Offset(7, 3.5), const Offset(9.75, 9.55), line);
      case RasqGlyph.calendar:
        // めくりの紙: 上の綴じ輪、左下の三角、右下の折れ、真ん中に小さな「1」。
        shape(poly(const [Offset(6, 6), Offset(19, 6), Offset(19, 17), Offset(16, 20), Offset(6, 20)]));
        canvas.drawPath(poly(const [Offset(16, 20), Offset(16, 17), Offset(19, 17)], close: false), line);
        canvas.drawPath(poly(const [Offset(6, 13), Offset(3, 20), Offset(6, 20)], close: false), line);
        canvas.drawCircle(const Offset(12.5, 3.6), 1.4, line);
        canvas.drawPath(poly(const [Offset(11.2, 10.8), Offset(12.8, 9.6), Offset(12.8, 16)], close: false), line);
      case RasqGlyph.lists:
        // 中をくり抜いた涙の滴(下が尖る)と、その下に上下に潰した四芒のきらめき。
        shape(Path()
          ..fillType = PathFillType.evenOdd
          ..moveTo(12, 14.5)
          ..cubicTo(4.5, 10, 5, 2, 12, 2)
          ..cubicTo(19, 2, 19.5, 10, 12, 14.5)
          ..close()
          ..addOval(Rect.fromCenter(center: const Offset(12, 7.6), width: 5.4, height: 7)));
        shape(Path()
          ..moveTo(12, 15.6)
          ..quadraticBezierTo(13, 18.2, 19.5, 19)
          ..quadraticBezierTo(13, 19.8, 12, 22.4)
          ..quadraticBezierTo(11, 19.8, 4.5, 19)
          ..quadraticBezierTo(11, 18.2, 12, 15.6)
          ..close());
      case RasqGlyph.plugin:
        // 傾いた板と、内側の弧、右上の小さな横棒。
        shape(poly(const [Offset(2.5, 10.5), Offset(6, 7), Offset(21, 15.5), Offset(17.5, 19.5)]));
        canvas.drawPath(Path()
          ..moveTo(6, 7)
          ..quadraticBezierTo(8.5, 16.5, 17.5, 19.5), line);
        shape(poly(const [Offset(12, 3.5), Offset(19.5, 3.5), Offset(19.5, 6), Offset(12, 6)]));
      case RasqGlyph.settings:
        // 四芒星と、その中の四角。上下左右に小さな三角。
        Offset at(double r, double deg) => Offset(12 + r * math.cos(deg * math.pi / 180), 12 + r * math.sin(deg * math.pi / 180));
        shape(poly([for (var k = 0; k < 8; k++) at(k.isEven ? 6.2 : 2.6, -90 + 45.0 * k)]));
        canvas.drawPath(poly([at(2.6, -45), at(2.6, 45), at(2.6, 135), at(2.6, 225)]), line);
        for (final deg in const [-90.0, 0.0, 90.0, 180.0]) {
          final tip = at(10.8, deg);
          final l = at(9, deg - 9), r = at(9, deg + 9);
          canvas.drawPath(poly([tip, l, r]), line);
        }
      case RasqGlyph.help:
        // 「?」: 六角形を小さな六角形でくり抜いた枠を、辺に垂直に切った欠片(左上と右下)。中に「i」(点と「1」)。
        const c = Offset(12, 12);
        const outerR = 10.0, innerR = 7.2;
        Offset vtx(double r, int k) => c + Offset(r * math.cos(k * math.pi / 3), r * math.sin(k * math.pi / 3));
        // 辺 k(頂点 k と k+1 の間)の上、頂点 k から割合 f の点。外の辺の点と、それに垂直な内の辺の点。
        Offset onOuter(int k, double f) => Offset.lerp(vtx(outerR, k), vtx(outerR, k + 1), f)!;
        Offset onInner(int k, double f) {
          final n = (k * 60 + 30) * math.pi / 180;
          final depth = (outerR - innerR) * math.cos(math.pi / 6);
          return onOuter(k, f) - Offset(math.cos(n), math.sin(n)) * depth;
        }
        // 左上の辺 (k = 3: 180°→240°) の真ん中の欠片。
        shape(poly([onOuter(3, 0.25), onOuter(3, 0.7), onInner(3, 0.7), onInner(3, 0.25)]));
        // 右下の角 (頂点 1 = 60°) をまたぐ欠片: 右下の辺 (k = 0) の後ろと、下の辺 (k = 1) の前。
        shape(poly([onOuter(0, 0.45), vtx(outerR, 1), onOuter(1, 0.45), onInner(1, 0.45), vtx(innerR, 1), onInner(0, 0.45)]));
        canvas.drawCircle(const Offset(12, 6.8), 1.3, line);
        canvas.drawPath(poly(const [Offset(10.6, 11.2), Offset(12.4, 9.9), Offset(12.4, 16.2)], close: false), line);
      case RasqGlyph.plusEdit:
        // 左上の L 字の枠と、右下の直角三角形。
        shape(poly(const [Offset(3.5, 4), Offset(18, 4), Offset(18, 7.5), Offset(7, 7.5), Offset(7, 15.5), Offset(3.5, 15.5)]));
        shape(poly(const [Offset(11.5, 20), Offset(20.5, 20), Offset(20.5, 12.5)]));
      case RasqGlyph.automation:
        // マクロ: 上に横棒と点、下に裾の割れた箱。
        shape(poly(const [Offset(4, 4), Offset(15, 4), Offset(15, 7), Offset(4, 7)]));
        canvas.drawCircle(const Offset(18.5, 5.5), 1.1, line);
        shape(poly(const [Offset(4, 10), Offset(20, 10), Offset(19, 15), Offset(20, 20), Offset(16, 18), Offset(12, 20), Offset(8, 18), Offset(4, 20), Offset(5, 15)]));
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) => old.glyph != glyph || old.color != color || old.selected != selected;
}
