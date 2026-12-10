import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

/// RASQ 独自のアイコン (ユーザーの手描きの下絵 2026-12-10)。Material の仮のアイコンの置き換え。
/// 24×24 の升目に、いくつかの領域(閉じた形)で描く(領域どうしの境目が仕切りの線になる)。色と大きさは [IconTheme] に従う([Icon] と同じ使い方)。
enum RasqGlyph { home, notify, dm, bookmark, calendar, lists, plugin, settings, help, plusEdit, automation }

/// アイコンの見た目 (D-885)。
/// - [color]: 独自のアイコンを色つき(選ばれていると領域ごとのグラデーション)。
/// - [mono]: 独自のアイコンを 1 色(指定の色の濃淡)で。検索・ASTell の画像もその色に染める。
/// - [legacy]: 元の Material のアイコン(β.1.11 まで)。検索・ASTell もそれに近い Material のアイコン。
enum RasqIconStyle {
  color,
  mono,
  legacy;

  static RasqIconStyle byName(Object? v) => values.firstWhere((e) => e.name == v, orElse: () => color);
}

/// アプリ全体のアイコンの見た目([RasqIconStyle])と、モノクロの色。包みが無ければ色つき。
class RasqIconStyleScope extends InheritedWidget {
  const RasqIconStyleScope({super.key, required this.style, this.monoColor, required super.child});

  final RasqIconStyle style;

  /// モノクロの色。null ならテーマの primary。
  final Color? monoColor;

  static RasqIconStyleScope? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<RasqIconStyleScope>();
  static RasqIconStyle styleOf(BuildContext context) => maybeOf(context)?.style ?? RasqIconStyle.color;

  /// モノクロの色(テーマの primary が既定)。
  static Color monoColorOf(BuildContext context) => maybeOf(context)?.monoColor ?? Theme.of(context).colorScheme.primary;

  @override
  bool updateShouldNotify(RasqIconStyleScope old) => style != old.style || monoColor != old.monoColor;
}

class RasqGlyphIcon extends StatelessWidget {
  const RasqGlyphIcon(this.glyph, {super.key, this.size, this.color, this.selected = false, this.semanticLabel});

  final RasqGlyph glyph;
  final double? size;

  /// 線の色(選ばれていないとき)。
  final Color? color;

  /// 選ばれている(下のタブなど): 線を消し、仕切られた領域ごとにグラデーションで塗る([gradients])。
  final bool selected;
  final String? semanticLabel;

  /// 色の表 (ユーザーのカラーパレット 2026-12-10、12 列 × 10 段。0 段目は白〜黒、1〜9 段目は暗い → 明るい)。
  static const grid = <List<Color>>[
    [Color(0xFFFFFFFF), Color(0xFFEBEBEB), Color(0xFFD6D6D6), Color(0xFFC2C2C2), Color(0xFFADADAD), Color(0xFF999999), Color(0xFF858585), Color(0xFF707070), Color(0xFF5C5C5C), Color(0xFF474747), Color(0xFF333333), Color(0xFF000000)],
    [Color(0xFF143648), Color(0xFF081C53), Color(0xFF0F0538), Color(0xFF2A093A), Color(0xFF360C1B), Color(0xFF541107), Color(0xFF532008), Color(0xFF53350D), Color(0xFF523E0F), Color(0xFF65611B), Color(0xFF505518), Color(0xFF2B3D16)],
    [Color(0xFF1E4C62), Color(0xFF102E76), Color(0xFF180B4E), Color(0xFF3F1255), Color(0xFF4E1629), Color(0xFF781E0E), Color(0xFF712F0F), Color(0xFF734C16), Color(0xFF73591A), Color(0xFF8B8629), Color(0xFF707625), Color(0xFF3F5623)],
    [Color(0xFF2E6C8B), Color(0xFF1941A2), Color(0xFF280B72), Color(0xFF591E77), Color(0xFF6F223D), Color(0xFFA62C17), Color(0xFFA0451A), Color(0xFFA06B23), Color(0xFF9F7D28), Color(0xFFC2BC3C), Color(0xFF9DA436), Color(0xFF587934)],
    [Color(0xFF3D8AB0), Color(0xFF2354CE), Color(0xFF331B8E), Color(0xFF702898), Color(0xFF8C2E4F), Color(0xFFCF3A20), Color(0xFFCA5A24), Color(0xFFC7862E), Color(0xFFC99F35), Color(0xFFF3EC4E), Color(0xFFC5D047), Color(0xFF729B44)],
    [Color(0xFF479ED3), Color(0xFF285FF4), Color(0xFF4724AB), Color(0xFF8C33B5), Color(0xFFAA395D), Color(0xFFEB512E), Color(0xFFED732E), Color(0xFFF2AE3D), Color(0xFFF4C944), Color(0xFFFDFB67), Color(0xFFDCEB5C), Color(0xFF85B952)],
    [Color(0xFF5AC4F6), Color(0xFF4F85F5), Color(0xFF5832E2), Color(0xFFAF42EA), Color(0xFFD44A7A), Color(0xFFEC6C58), Color(0xFFEF8C56), Color(0xFFF3B757), Color(0xFFF5CD5B), Color(0xFFFDF780), Color(0xFFE6EE7A), Color(0xFFA3D16E)],
    [Color(0xFF78D3F7), Color(0xFF7FA5F8), Color(0xFF7E51F4), Color(0xFFC45FF5), Color(0xFFDE789D), Color(0xFFEF9286), Color(0xFFF2A984), Color(0xFFF6C983), Color(0xFFF8DA85), Color(0xFFFEF9A0), Color(0xFFEBF19B), Color(0xFFBADB93)],
    [Color(0xFFA5E0F9), Color(0xFFADC5FA), Color(0xFFAB8DF6), Color(0xFFD695F7), Color(0xFFE8A7BF), Color(0xFFF4B8B1), Color(0xFFF6C7AF), Color(0xFFF8DAAE), Color(0xFFF9E4AF), Color(0xFFFEFBC0), Color(0xFFF2F6BD), Color(0xFFD2E7B9)],
    [Color(0xFFD2EEFD), Color(0xFFD5E1FC), Color(0xFFD6C9FA), Color(0xFFE9CBFB), Color(0xFFF2D4DF), Color(0xFFF9DCD9), Color(0xFFFAE3D7), Color(0xFFFBECD6), Color(0xFFFCF2D8), Color(0xFFFDFCDF), Color(0xFFF7F9DE), Color(0xFFE1EDD6)],
  ];

  /// 領域ごとのグラデーション: (始まりの段, 列, 終わりの段, 列)。[grid] の升目で、段は 1〜4、列は 1〜3(端は反対へ回り込む)ずらす。
  /// 上の 4 段(白〜黒と暗い 3 段)は使わない(4〜9 段)。明るい段(左上)から暗い段(右下)へ。色合いは Microsoft の製品の色を手本にする。
  /// 近くの領域どうしは、どちらの端も 1 升ぶんしか違わない色にしない。領域の順に使い、足りない分は最後のものを使う
  /// (設定の 4 つの三角は同じ色)。プラグインの十字・マクロの葉の軸は、領域の後ろの番号。
  static const gradients = <RasqGlyph, List<(int, int, int, int)>>{
    RasqGlyph.home: [(7, 0, 4, 1), (7, 10, 4, 11), (8, 5, 5, 4)], // Edge の水色・緑に、赤
    RasqGlyph.notify: [(7, 3, 4, 2), (8, 7, 5, 6), (8, 5, 7, 4)], // 上は紫、胴は Office の橙、丸は薄い赤(検索のアイコンの色)
    RasqGlyph.dm: [(8, 5, 6, 4), (6, 0, 4, 1)], // 赤と、Outlook の水色の蓋
    RasqGlyph.bookmark: [(8, 3, 6, 2), (5, 5, 4, 4)], // OneNote の紫と、上は鮮やかな赤
    RasqGlyph.calendar: [(6, 1, 4, 2), (8, 0, 5, 11), (8, 4, 6, 3), (7, 6, 4, 5)], // 紙は白(暗いテーマでは黒)で、縁と「1」が青。水色の三角、折れ、橙の綴じ輪
    RasqGlyph.lists: [(7, 9, 5, 8), (7, 5, 5, 4)], // 黄色の滴と赤のきらめき
    RasqGlyph.plugin: [(7, 5, 4, 6), (7, 11, 4, 10), (7, 1, 4, 0), (8, 8, 6, 7)], // Microsoft のロゴの 4 色
    RasqGlyph.settings: [(8, 2, 6, 1), (8, 0, 4, 1), (7, 8, 4, 7)], // 藍の星・白(暗いテーマでは黒)の四角・山吹の三角
    RasqGlyph.help: [(8, 0, 4, 1), (6, 1, 4, 3), (7, 6, 4, 5), (8, 2, 6, 3)], // Edge の水色と青、橙の点
    RasqGlyph.plusEdit: [(7, 3, 4, 4), (8, 6, 6, 5)], // Clipchamp
    RasqGlyph.automation: [(6, 1, 4, 2), (7, 6, 5, 5), (7, 8, 4, 7), (7, 8, 4, 7)], // RAi の色: アンテナの青、コーンの橙。イチョウは葉も軸も金色
  };

  /// Material のアイコン → 独自のアイコンと「選ばれている」(D-886)。[RasqSkinIcon] がこれで差し替える
  /// (ボタン・投稿の操作の列など、Material のアイコンを渡している所がそのまま独自のアイコンになる)。
  /// 塗りつぶしの Material(ブックマーク済みなど)は選ばれた形(色つきならグラデーション)。
  static final Map<int, (RasqGlyph, bool)> fromMaterial = {
    for (final e in <(IconData, RasqGlyph, bool)>[
      (Icons.bookmark_border, RasqGlyph.bookmark, false),
      (Icons.bookmark_outline, RasqGlyph.bookmark, false),
      (Icons.bookmarks_outlined, RasqGlyph.bookmark, false),
      (Icons.bookmark, RasqGlyph.bookmark, true),
      (Icons.bookmarks, RasqGlyph.bookmark, true),
      (Icons.calendar_month_outlined, RasqGlyph.calendar, false),
      (Icons.calendar_today_outlined, RasqGlyph.calendar, false),
      (Icons.calendar_month, RasqGlyph.calendar, true),
      (Icons.calendar_today, RasqGlyph.calendar, true),
      (Icons.list_alt_outlined, RasqGlyph.lists, false),
      (Icons.list_alt, RasqGlyph.lists, true),
    ])
      e.$1.codePoint: (e.$2, e.$3),
  };

  /// 元の Material のアイコン(ふだん, 選ばれている)。[RasqIconStyle.legacy] で使う。
  static const legacyIcons = <RasqGlyph, (IconData, IconData)>{
    RasqGlyph.home: (Icons.home_outlined, Icons.home),
    RasqGlyph.notify: (Icons.notifications_none, Icons.notifications),
    RasqGlyph.dm: (Icons.mail_outline, Icons.mail),
    RasqGlyph.bookmark: (Icons.bookmark_border, Icons.bookmark),
    RasqGlyph.calendar: (Icons.calendar_month_outlined, Icons.calendar_month),
    RasqGlyph.lists: (Icons.list_alt_outlined, Icons.list_alt),
    RasqGlyph.plugin: (Icons.extension_outlined, Icons.extension),
    RasqGlyph.settings: (Icons.settings_outlined, Icons.settings),
    RasqGlyph.help: (Icons.help_outline, Icons.help),
    RasqGlyph.plusEdit: (Icons.auto_fix_high_outlined, Icons.auto_fix_high),
    RasqGlyph.automation: (Icons.auto_awesome_outlined, Icons.auto_awesome),
  };

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final s = size ?? theme.size ?? 24;
    final c = color ?? theme.color ?? Theme.of(context).colorScheme.onSurface;
    final style = RasqIconStyleScope.styleOf(context);
    if (style == RasqIconStyle.legacy) {
      final (outline, filled) = legacyIcons[glyph]!;
      return Icon(selected ? filled : outline, size: s, color: color, semanticLabel: semanticLabel);
    }
    final mono = style == RasqIconStyle.mono ? RasqIconStyleScope.monoColorOf(context) : null;
    return Semantics(
      label: semanticLabel,
      excludeSemantics: semanticLabel == null,
      child: SizedBox.square(
        dimension: s,
        child: CustomPaint(painter: _GlyphPainter(glyph, c, selected, Theme.of(context).brightness == Brightness.dark, mono)),
      ),
    );
  }
}

/// 1 つのアイコンの形。
/// - [regions]: 閉じた領域。後のものが前のものの上に重なる(下を隠す)。選ばれていると、ここだけを塗る。
/// - [cuts]: 開いた線(カレンダーの「1」など)。選ばれていないと線、選ばれていると塗りから抜く。
/// - [solid]: 開いた線のまま塗る部品(十字・葉の軸)。選ばれていると太い線をグラデーションで。
class _Shape {
  _Shape({this.regions = const [], this.cuts = const [], this.solid = const [], this.plain = const {}, this.outlined = const {}});
  final List<Path> regions;
  final List<Path> cuts;
  final List<Path> solid;

  /// 選ばれていても白(暗いテーマでは黒)で塗る領域の番号。
  final Set<int> plain;

  /// [plain] のうち、縁をその領域のグラデーションで描くもの。縁があると [cuts] も同じ色の線で描く。
  final Set<int> outlined;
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
        (Path()..addOval(Rect.fromCircle(center: const Offset(12, 20.2), radius: 2.6))).transform(m),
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
          _poly(const [Offset(6, 6), Offset(19, 6), Offset(19, 17.5), Offset(16, 20.5), Offset(6, 20.5)]),
          _poly(const [Offset(6, 9.5), Offset(1.5, 20.5), Offset(6, 20.5)]),
          _poly(const [Offset(16, 20.5), Offset(16, 17.5), Offset(19, 17.5)]),
          Path()..addOval(Rect.fromCircle(center: const Offset(12.5, 3.4), radius: 2.0)),
        ],
        plain: const {0},
        outlined: const {0},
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
          for (final o in const [Offset(2.5, 2.5), Offset(13, 2.5), Offset(2.5, 13)])
            Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(o.dx, o.dy, 8.5, 8.5), const Radius.circular(1.2))),
        ],
        solid: [
          Path()
            ..moveTo(17.25, 13.3)
            ..lineTo(17.25, 21.2)
            ..moveTo(13.3, 17.25)
            ..lineTo(21.2, 17.25),
        ],
      );
    case RasqGlyph.settings:
      // 45 度傾けた四芒星と、その中の四角(菱形)。上下左右に小さな三角。
      Offset at(double r, double deg) => Offset(12 + r * math.cos(deg * math.pi / 180), 12 + r * math.sin(deg * math.pi / 180));
      return _Shape(regions: [
        _poly([for (var k = 0; k < 8; k++) at(k.isEven ? 8.0 : 3.6, -45 + 45.0 * k)]),
        _poly([at(3.6, 0), at(3.6, 90), at(3.6, 180), at(3.6, 270)]),
        for (final deg in const [-90.0, 0.0, 90.0, 180.0]) _poly([at(11.8, deg), at(8.4, deg - 15), at(8.4, deg + 15)]),
      ], plain: const {1});
    case RasqGlyph.help:
      // 〈 i 〉: 六角形を小さな六角形でくり抜いた枠の、左右の角の欠片を括弧に、中に「i」(点と、直角に折れた太めの「1」)。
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
        Path()..addOval(Rect.fromCircle(center: const Offset(12.9, 4.6), radius: 1.7)),
        _poly(const [Offset(9, 8), Offset(14.4, 8), Offset(14.4, 19), Offset(11.4, 19), Offset(11.4, 10.9), Offset(9, 10.9)]),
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
  _GlyphPainter(this.glyph, this.color, this.selected, this.dark, this.mono);

  final RasqGlyph glyph;
  final Color color;
  final bool selected;
  final bool dark;

  /// モノクロの色(null なら色つき)。
  final Color? mono;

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
      // 線を消し、領域ごとにグラデーション。つながっている領域は、すき間を入れずに色の違いで分ける。
      final table = RasqGlyphIcon.gradients[glyph]!;
      // モノクロ: 指定の色を、領域ごとに明るさを変えた 2 色に(隣の領域と見分けられるように、番号ごとに明暗を交互に)。
      List<Color> monoColors(int i) {
        final h = HSLColor.fromColor(mono!);
        double l(double v) => v.clamp(0.12, 0.88);
        const steps = [0.0, 0.16, -0.14, 0.28, -0.24];
        final base = h.lightness + steps[i % steps.length];
        return [h.withLightness(l(base + 0.1)).toColor(), h.withLightness(l(base - 0.1)).toColor()];
      }

      Shader shader(int i, Rect b) {
        final (r1, c1, r2, c2) = table[math.min(i, table.length - 1)];
        final colors = mono != null ? monoColors(math.min(i, table.length - 1)) : [RasqGlyphIcon.grid[r1][c1], RasqGlyphIcon.grid[r2][c2]];
        return LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight).createShader(b);
      }

      for (var i = 0; i < shape.regions.length; i++) {
        final r = shape.regions[i];
        if (shape.plain.contains(i)) {
          canvas.drawPath(r, Paint()..color = dark ? Colors.black : Colors.white);
          if (shape.outlined.contains(i)) canvas.drawPath(r, stroke(1.5)..shader = shader(i, r.getBounds()));
        } else {
          canvas.drawPath(r, Paint()..shader = shader(i, r.getBounds()));
        }
      }
      for (var i = 0; i < shape.solid.length; i++) {
        final p = shape.solid[i];
        canvas.drawPath(p, stroke(2.6)..shader = shader(shape.regions.length + i, p.getBounds().inflate(1.3)));
      }
      // 抜き(カレンダーの「1」)。縁つきの白い紙の上なら、縁と同じ色の線で描く。
      final onPlain = shape.outlined.isNotEmpty;
      final cut = onPlain ? (stroke(1.6)..shader = shader(shape.outlined.first, const Rect.fromLTWH(6, 6, 13, 14.5))) : (stroke(1.6)..blendMode = BlendMode.clear);
      for (final p in shape.cuts) {
        canvas.drawPath(p, cut);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlyphPainter old) => old.glyph != glyph || old.color != color || old.selected != selected || old.dark != dark || old.mono != mono;
}
