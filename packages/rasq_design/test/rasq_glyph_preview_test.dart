import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_design/rasq_design.dart';

void main() {
  testWidgets('glyph preview', (tester) async {
    final key = GlobalKey();
    tester.view.physicalSize = const Size(1300, 620);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: RepaintBoundary(
        key: key,
        child: Container(
          color: const Color(0xFFF4F4F4),
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final sel in [false, true])
              Row(mainAxisSize: MainAxisSize.min, children: [
                for (final g in RasqGlyph.values) Padding(padding: const EdgeInsets.all(4), child: RasqGlyphIcon(g, size: 96, color: Colors.black, selected: sel)),
              ]),
            // monoRow: モノクロ(赤)。
            RasqIconStyleScope(
              style: RasqIconStyle.mono,
              monoColor: const Color(0xFFEC6C58),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                for (final g in RasqGlyph.values) Padding(padding: const EdgeInsets.all(4), child: RasqGlyphIcon(g, size: 96, selected: true)),
              ]),
            ),
            // darkRow: 暗いテーマの選ばれた形。
            Theme(
              data: ThemeData(brightness: Brightness.dark),
              child: ColoredBox(color: const Color(0xFF1C1C1E), child: Row(mainAxisSize: MainAxisSize.min, children: [
                for (final g in RasqGlyph.values) Padding(padding: const EdgeInsets.all(4), child: RasqGlyphIcon(g, size: 96, selected: true)),
              ])),
            ),
            Row(mainAxisSize: MainAxisSize.min, children: [
              for (final g in RasqGlyph.values) Padding(padding: const EdgeInsets.all(4), child: SizedBox(width: 96, child: Center(child: RasqGlyphIcon(g, size: 24, color: Colors.black)))),
            ]),
          ]),
        ),
      ),
    ));
    final out = Platform.environment['GLYPH_OUT'];
    if (out == null) return;
    final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final bytes = await tester.runAsync(() async {
      final img = await b.toImage(pixelRatio: 1);
      return (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    });
    File(out).writeAsBytesSync(bytes!);
  });
}
