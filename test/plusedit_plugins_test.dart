import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_model.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_render.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_effects.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_plugins.dart';
import 'package:rasq_client/features/plugins/slot_plugins.dart' show SlotManifest;

// D-718: ExE プラグインの宣言(マニフェストの `exedit`)。
void main() {
  test('効果の宣言: (A) 組み込みのシェーダーの並び、(B) wasm、パラメーターの範囲、カーブは効果にしない', () {
    final m = SlotManifest.fromJson({
      'id': 'sample.exe',
      'name': 'ExE',
      'exedit': [
        {'id': 'bounce', 'kind': 'curve', 'label': {'ja': 'はずむ', 'en': 'Bounce'}},
        {'id': 'glow', 'kind': 'pixel', 'label': 'Glow', 'shaders': ['edge', 'noise', 'bogus'], 'params': [{'name': 'strength', 'label': '強さ', 'min': 1, 'max': 0, 'value': 5}]},
        {'id': 'invert', 'kind': 'pixel', 'wasm': true, 'label': {'ja': '反転'}},
        {'id': 'bad', 'kind': 'nope'},
        {'kind': 'pixel'},
      ],
    });
    final specs = plusEditSpecsOf(m.id, m.exedit);
    expect(specs.map((x) => x.id), ['plugin:sample.exe/glow', 'plugin:sample.exe/invert']);
    final glow = specs.first;
    expect(glow.shaders, [PlusEditShader.edge, PlusEditShader.noise]);
    expect(glow.wasmPixels, isFalse);
    expect((glow.params.single.min, glow.params.single.max, glow.params.single.value), (0.0, 1.0, 1.0), reason: '逆の範囲は入れ替え、既定は範囲に');
    expect(specs.last.wasmPixels, isTrue);
    expect(specs.last.labelFor('ja'), '反転');
    expect(plusEditCurveIdsOf(m.id, m.exedit), ['plugin:sample.exe/bounce']);
  });

  test('図形の命令: 知らない命令・形の違うものは捨て、色は #RRGGBB / #AARRGGBB', () {
    expect(PlusEditDrawOp.fromJson({'op': 'circle', 'cx': 0.5, 'cy': 0.5, 'r': 0.2, 'color': '#FF0000'})!.color, const Color(0xFFFF0000));
    expect(PlusEditDrawOp.fromJson({'op': 'fan', 'color': '#80FF0000', 'stroke': 999})!.stroke, 200);
    expect(PlusEditDrawOp.fromJson({'op': 'path'}), isNull);
    expect(PlusEditDrawOp.fromJson('x'), isNull);
  });

  testWidgets('プラグインの図形と変形を、書き出しのフレームで描く', (tester) async {
    final shapeSpec = PlusEditEffectSpec(id: 'plugin:p/disc', kind: PlusEditEffectKind.shape, label: const {'ja': '円'}, pluginId: 'p');
    final moveSpec = PlusEditEffectSpec(id: 'plugin:p/shift', kind: PlusEditEffectKind.transform, label: const {'ja': 'ずらす'}, pluginId: 'p');
    PlusEditEffectSpec? specOf(String id) => id == shapeSpec.id ? shapeSpec : (id == moveSpec.id ? moveSpec : plusEditBuiltinSpec(id));
    const o = PlusEditObject(id: 's', kind: PlusEditKind.shape, layer: 0, start: Duration.zero, length: Duration(seconds: 1), effects: [
      PlusEditEffect(id: 'a', spec: 'plugin:p/disc'),
      PlusEditEffect(id: 'b', spec: 'plugin:p/shift'),
    ]);
    final p = PlusEditProject(canvas: const Size(64, 64), objects: const [o]);
    final img = (await tester.runAsync(() => renderPlusEditFrame(project: p, at: Duration.zero, out: const Size(64, 64), frames: const {}, specOf: specOf, hooks: _Fake())))!;
    final data = (await tester.runAsync(() => img.toByteData(format: ui.ImageByteFormat.rawRgba)))!;
    int red(int x, int y) => data.getUint8((y * 64 + x) * 4);
    expect(red(42, 32), greaterThan(200), reason: '円(中心 32,32)を右へ 10 ずらした所');
    expect(red(18, 32), lessThan(20), reason: 'ずらす前の左の端はもう黒');
  });
}

class _Fake implements PlusEditPluginHooks {
  @override
  Future<Uint8List?> pixels(PlusEditEffectSpec spec, Uint8List rgba, int width, int height, Map<String, double> params, double time) async => null;

  @override
  Future<Matrix4?> transform(PlusEditEffectSpec spec, Size size, Map<String, double> params, double time) async => Matrix4.translationValues(10, 0, 0);

  @override
  Future<List<PlusEditDrawOp>?> shape(PlusEditEffectSpec spec, Size size, Map<String, double> params, double time) async =>
      [PlusEditDrawOp.fromJson({'op': 'circle', 'cx': 0.5, 'cy': 0.5, 'r': 0.2, 'color': '#FF0000'})!];
}
