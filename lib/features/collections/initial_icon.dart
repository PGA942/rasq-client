import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:rasq_design/rasq_design.dart';

/// 頭文字のアイコンの地の色 (D-927)。頭文字から決める(打っている間に色が変わらない)。
const initialIconColors = <Color>[RasqColors.sub, RasqColors.navy, RasqColors.accent, RasqColors.salmon, RasqColors.info, Color(0xFF5E8C3A), Color(0xFF8A5CB8), Color(0xFF2C9A8F)];

/// 名前の頭文字(空なら ?)。英字は大文字。
String initialOf(String name) {
  final c = name.trim().characters.firstOrNull;
  return c == null ? '?' : c.toUpperCase();
}

/// 頭文字から決まる地の色。
Color initialIconColorOf(String name) {
  var h = 0;
  for (final u in initialOf(name).codeUnits) {
    h = (h * 31 + u) & 0x7fffffff;
  }
  return initialIconColors[h % initialIconColors.length];
}

/// リスト / クリップを作るときの既定のアイコン (D-927、ユーザー指定 2026-12-14「頭文字だけ入る感じ」)。色の面に頭文字を 1 つ。
/// 前は Swing の柄だった(D-911)。四角の PNG(角は表示する側で丸める)。
Future<Uint8List> renderInitialIcon(String name, {int size = 512}) async {
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec);
  final s = size.toDouble();
  canvas.drawRect(Rect.fromLTWH(0, 0, s, s), Paint()..color = initialIconColorOf(name));
  final painter = TextPainter(
    text: TextSpan(text: initialOf(name), style: TextStyle(color: Colors.white, fontSize: s * 0.5, fontWeight: FontWeight.w700, height: 1)),
    textDirection: TextDirection.ltr,
  )..layout();
  painter.paint(canvas, Offset((s - painter.width) / 2, (s - painter.height) / 2));
  painter.dispose();
  final img = await rec.endRecording().toImage(size, size);
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  img.dispose();
  return data!.buffer.asUint8List();
}

/// 頭文字の既定のアイコンを、名前の頭文字が変わるたびに作り直してフォームへ入れる (D-927)。戻り値 = 止める。
VoidCallback bindInitialIcon(TextEditingController name, void Function(Uint8List png) onIcon) {
  var generation = 0;
  var last = '\u0000';
  Future<void> render() async {
    final current = initialOf(name.text);
    if (current == last) return;
    last = current;
    final mine = ++generation;
    final png = await renderInitialIcon(name.text);
    if (mine == generation) onIcon(png);
  }

  void listener() => render().catchError((Object _) {});
  name.addListener(listener);
  listener();
  return () {
    generation++;
    name.removeListener(listener);
  };
}
