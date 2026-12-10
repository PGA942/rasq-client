import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_design/rasq_design.dart';

void main() {
  testWidgets('glyph preview', (tester) async {
    final key = GlobalKey();
    tester.view.physicalSize = const Size(1200, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: RepaintBoundary(
        key: key,
        child: Container(
          color: Colors.white,
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final sel in [false, true])
              Row(mainAxisSize: MainAxisSize.min, children: [
                for (final g in RasqGlyph.values) Padding(padding: const EdgeInsets.all(10), child: RasqGlyphIcon(g, size: 64, color: Colors.black, selected: sel)),
              ]),
            Row(mainAxisSize: MainAxisSize.min, children: [
              for (final g in RasqGlyph.values) Padding(padding: const EdgeInsets.all(10), child: SizedBox(width: 64, child: Center(child: RasqGlyphIcon(g, size: 24, color: Colors.black)))),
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
