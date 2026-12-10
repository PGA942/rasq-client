import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:pro_image_editor/pro_image_editor.dart';

import 'plusedit_model.dart';

/// 通常の編集のテキストの文字の大きさの基準(pro_image_editor の `TextEditorConfigs.initFontSize` の既定)。
const plusEditEditorFontSize = 24.0;

/// ベクターのオブジェクト (D-774、ユーザー指定 2026-11-30「PlusEdit に持ってくるオブジェクト(特にペイントオブジェクト系)は絵では
/// ない形式に」): 通常の編集で描いた線(`PaintLayer`)・テキスト(`TextLayer`)・絵文字(`EmojiLayer`)を、絵にせずレイヤーのデータの
/// まま持ち、ここで描く(拡大してもぼやけない)。データは `{'layer': Layer.toMap()}`。
final _layers = Expando<Layer>();

/// [o] のレイヤー(データから作り直す。同じデータは 1 回だけ)。読めなければ null。
Layer? plusEditLayerOf(PlusEditObject o) {
  final d = o.data;
  if (d == null) return null;
  final cached = _layers[d];
  if (cached != null) return cached;
  final raw = d['layer'];
  if (raw is! Map) return null;
  try {
    final l = Layer.fromMap(Map<String, dynamic>.from(raw));
    _layers[d] = l;
    return l;
  } catch (_) {
    return null;
  }
}

/// ベクターの中身を [rect](画面の縦横比の枠)に収めて描く。[rotationDeg] = 枠の中心のまわりの向き(度)。
void paintPlusEditVector(Canvas canvas, PlusEditObject o, Rect rect, {double rotationDeg = 0}) {
  final size = o.contentSize;
  final layer = plusEditLayerOf(o);
  if (size == null || size.isEmpty || layer == null || rect.isEmpty) return;
  final f = math.min(rect.width / size.width, rect.height / size.height);
  canvas
    ..save()
    ..translate(rect.center.dx, rect.center.dy)
    ..rotate(rotationDeg * math.pi / 180)
    ..scale(o.flipX ? -f : f, o.flipY ? -f : f)
    ..translate(-size.width / 2, -size.height / 2);
  switch (layer) {
    case PaintLayer():
      for (final item in layer.items) {
        DrawPaintItem(item: item, scale: layer.scale, opacity: layer.opacity).paint(canvas, layer.size);
      }
    case TextLayer():
      _paintText(canvas, layer, size);
    case EmojiLayer():
      final tp = TextPainter(text: TextSpan(text: layer.emoji, style: TextStyle(fontSize: plusEditEditorFontSize * layer.scale)), textDirection: TextDirection.ltr)..layout();
      tp.paint(canvas, Offset((size.width - tp.width) / 2, (size.height - tp.height) / 2));
      tp.dispose();
    default:
      break;
  }
  canvas.restore();
}

void _paintText(Canvas canvas, TextLayer layer, Size size) {
  final fontSize = plusEditEditorFontSize * layer.scale * layer.fontScale;
  final base = layer.textStyle ?? const TextStyle();
  final style = base.copyWith(fontSize: fontSize, color: layer.color);
  final tp = TextPainter(text: TextSpan(text: layer.text, style: style), textAlign: layer.align, textDirection: TextDirection.ltr)
    ..layout(maxWidth: layer.maxTextWidth == null ? size.width : layer.maxTextWidth! * layer.scale);
  // 背景(通常の編集は行ごとの角丸。ここでは中身の枠いっぱいの角丸 1 つにする)。
  if (layer.background.a > 0) {
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(fontSize * 0.3)), Paint()..color = layer.background);
  }
  final dx = switch (layer.align) {
    TextAlign.left || TextAlign.start => 0.0,
    TextAlign.right || TextAlign.end => size.width - tp.width,
    _ => (size.width - tp.width) / 2,
  };
  tp.paint(canvas, Offset(dx, (size.height - tp.height) / 2));
  tp.dispose();
}

/// 見本のベクター (D-774)。
class PlusEditVectorPainter extends CustomPainter {
  PlusEditVectorPainter(this.o, {this.rotationDeg = 0});
  final PlusEditObject o;
  final double rotationDeg;

  @override
  void paint(Canvas canvas, Size size) => paintPlusEditVector(canvas, o, Offset.zero & size, rotationDeg: rotationDeg);

  @override
  bool shouldRepaint(PlusEditVectorPainter old) => !identical(old.o, o) || old.rotationDeg != rotationDeg;
}
