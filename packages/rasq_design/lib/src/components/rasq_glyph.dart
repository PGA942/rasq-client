import 'dart:math' as math;

import 'package:flutter/material.dart';

/// RASQ 独自のアイコン (ユーザーの手描きの下絵 2026-12-10)。Material の仮のアイコンの置き換え。
/// 24×24 の升目に線で描く。色と大きさは [IconTheme] に従う([Icon] と同じ使い方)。
enum RasqGlyph { home, notify, dm, bookmark, calendar, lists, plugin, settings, help, plusEdit }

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
        // 五角形の家。下に戸口の切り欠き、左の軒から戸口へ斜めの線、右に柱。
        shape(poly(const [Offset(4, 10), Offset(12, 3), Offset(20, 10), Offset(20, 20), Offset(14.5, 20), Offset(11, 15.5), Offset(8, 20), Offset(4, 20)]));
        canvas.drawLine(const Offset(4, 10), const Offset(11, 15.5), line);
        canvas.drawLine(const Offset(16.5, 9.5), const Offset(16.5, 20), line);
      case RasqGlyph.notify:
        // 横から見た鐘(扇形)と、下の小さな丸。
        shape(Path()
          ..moveTo(6, 4)
          ..quadraticBezierTo(19, 5.5, 20.5, 16.5)
          ..lineTo(5, 16.5)
          ..close());
        canvas.drawLine(const Offset(10.5, 6), const Offset(7.5, 14.5), line);
        canvas.drawCircle(const Offset(12.5, 19.5), 1.6, line);
      case RasqGlyph.dm:
        // 封筒: 左の縁と底、左上から右下への折り返し、右半分は丸い蓋。
        shape(Path()
          ..moveTo(3.5, 6.5)
          ..lineTo(3.5, 18)
          ..lineTo(20.5, 18)
          ..arcToPoint(const Offset(11.5, 11.2), radius: const Radius.circular(5.2), clockwise: false)
          ..close());
        canvas.drawLine(const Offset(3.5, 6.5), const Offset(20.5, 18), line);
      case RasqGlyph.bookmark:
        // 左は縦、右は弧、下は内側へ切れ込む。
        shape(Path()
          ..moveTo(7, 3.5)
          ..quadraticBezierTo(17.5, 5, 17.5, 20.5)
          ..lineTo(12, 14.5)
          ..lineTo(7, 20.5)
          ..close());
        canvas.drawLine(const Offset(7, 3.5), const Offset(12, 14.5), line);
      case RasqGlyph.calendar:
        // めくりの紙: 上の綴じ輪、左下の三角、右下の折れ、真ん中に小さな「1」。
        shape(poly(const [Offset(6, 6), Offset(19, 6), Offset(19, 17), Offset(16, 20), Offset(6, 20)]));
        canvas.drawPath(poly(const [Offset(16, 20), Offset(16, 17), Offset(19, 17)], close: false), line);
        canvas.drawPath(poly(const [Offset(6, 13), Offset(3, 20), Offset(6, 20)], close: false), line);
        canvas.drawCircle(const Offset(12.5, 3.6), 1.4, line);
        canvas.drawPath(poly(const [Offset(11.2, 10.8), Offset(12.8, 9.6), Offset(12.8, 16)], close: false), line);
      case RasqGlyph.lists:
        // 左上の丸と、そこから右上へ抜ける弧。右に短い枠と、下に長い枠。
        canvas.drawCircle(const Offset(6, 8), 1.8, line);
        canvas.drawPath(Path()
          ..moveTo(4.5, 20.5)
          ..quadraticBezierTo(6.5, 9.5, 19.5, 5.5), line);
        canvas.drawLine(const Offset(6, 9.8), const Offset(5, 15), line);
        shape(poly(const [Offset(12, 10), Offset(16.5, 10), Offset(16.5, 13.2), Offset(12, 13.2)]));
        shape(poly(const [Offset(10, 16.5), Offset(20, 16.5), Offset(20, 19.5), Offset(10, 19.5)]));
      case RasqGlyph.plugin:
        // 傾いた板と、内側の弧、右上の小さな横棒。
        shape(poly(const [Offset(2.5, 10.5), Offset(6, 7), Offset(21, 15.5), Offset(17.5, 19.5)]));
        canvas.drawPath(Path()
          ..moveTo(6, 7)
          ..quadraticBezierTo(8.5, 16.5, 17.5, 19.5), line);
        shape(poly(const [Offset(12, 3.5), Offset(19.5, 3.5), Offset(19.5, 6), Offset(12, 6)]));
      case RasqGlyph.settings:
        // 重ねた三角(六芒星)と、上下左右の小さな三角。
        Offset at(double r, double deg) => Offset(12 + r * math.cos(deg * math.pi / 180), 12 + r * math.sin(deg * math.pi / 180));
        shape(poly([at(6.5, -90), at(6.5, 30), at(6.5, 150)]));
        shape(poly([at(6.5, 90), at(6.5, 210), at(6.5, 330)]));
        for (final deg in const [-90.0, 0.0, 90.0, 180.0]) {
          final tip = at(10.8, deg);
          final l = at(9, deg - 9), r = at(9, deg + 9);
          canvas.drawPath(poly([tip, l, r]), line);
        }
      case RasqGlyph.help:
        // 崩した「?」: 左上の鉤、丸、斜めの軸、右下の足。
        shape(poly(const [Offset(3.5, 6.5), Offset(5.5, 3.5), Offset(9, 5), Offset(7, 8)]));
        canvas.drawCircle(const Offset(12.5, 6), 1.4, line);
        canvas.drawPath(poly(const [Offset(10, 10), Offset(13, 10), Offset(15, 17)]), line);
        canvas.drawPath(poly(const [Offset(14.5, 18.5), Offset(18.5, 18.5), Offset(20.5, 15.5), Offset(19, 15)], close: false), line);
      case RasqGlyph.plusEdit:
        // 左上の L 字の枠と、右下の直角三角形。
        shape(poly(const [Offset(3.5, 4), Offset(18, 4), Offset(18, 7.5), Offset(7, 7.5), Offset(7, 15.5), Offset(3.5, 15.5)]));
        shape(poly(const [Offset(11.5, 20), Offset(20.5, 20), Offset(20.5, 12.5)]));
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) => old.glyph != glyph || old.color != color || old.selected != selected;
}
