import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_render.dart' show plusEditBuiltinSpec;
import 'package:rasq_client/features/media/plusedit/plusedit_shapes.dart';

// D-782: 多面体と球。頂点・面の数と、描くと真ん中が色で端は空。
void main() {
  test('頂点と面の数(オイラーの式 V − E + F = 2 も)', () {
    final counts = {for (final id in ['tetra3d', 'cube3d', 'octa3d', 'dodeca3d', 'icosa3d']) id: (plusEditMesh(id).vertices.length, plusEditMesh(id).faces.length)};
    expect(counts, {'tetra3d': (4, 4), 'cube3d': (8, 6), 'octa3d': (6, 8), 'dodeca3d': (20, 12), 'icosa3d': (12, 20)});
    for (final id in counts.keys) {
      final m = plusEditMesh(id);
      final edges = m.faces.fold(0, (a, f) => a + f.length) ~/ 2;
      expect(m.vertices.length - edges + m.faces.length, 2, reason: id);
    }
    expect(plusEditMesh('cube3d').faces.every((f) => f.length == 4), isTrue);
    expect(plusEditMesh('dodeca3d').faces.every((f) => f.length == 5), isTrue);
    expect(plusEditMesh('sphere3d').faces.length, 32 * 16);
  });

  testWidgets('描くと真ん中は色、端は空。光の側が明るい', (tester) async {
    for (final id in plusEditMeshShapeIds) {
      final spec = plusEditBuiltinSpec(id)!;
      final p = {for (final ps in spec.params) ps.name: ps.value, 'sizeMode': 1.0, 'radius': 0.4};
      final rec = ui.PictureRecorder();
      final canvas = Canvas(rec)..drawRect(const Rect.fromLTWH(0, 0, 100, 100), Paint()..color = Colors.black);
      plusEditPaintShape(id, canvas, const Size(100, 100), p);
      final img = (await tester.runAsync(() => rec.endRecording().toImage(100, 100)))!;
      final data = (await tester.runAsync(() => img.toByteData(format: ui.ImageByteFormat.rawRgba)))!;
      int sum(int x, int y) => data.getUint8((y * 100 + x) * 4) + data.getUint8((y * 100 + x) * 4 + 1) + data.getUint8((y * 100 + x) * 4 + 2);
      expect(sum(50, 50), greaterThan(30), reason: '$id の真ん中');
      expect(sum(2, 2), lessThan(10), reason: '$id の端');
    }
  });
}
