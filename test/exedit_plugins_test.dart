import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/media/exedit/exedit_effects.dart';
import 'package:rasq_client/features/media/exedit/exedit_plugins.dart';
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
    final specs = exEditSpecsOf(m.id, m.exedit);
    expect(specs.map((x) => x.id), ['plugin:sample.exe/glow', 'plugin:sample.exe/invert']);
    final glow = specs.first;
    expect(glow.shaders, [ExEditShader.edge, ExEditShader.noise]);
    expect(glow.wasmPixels, isFalse);
    expect((glow.params.single.min, glow.params.single.max, glow.params.single.value), (0.0, 1.0, 1.0), reason: '逆の範囲は入れ替え、既定は範囲に');
    expect(specs.last.wasmPixels, isTrue);
    expect(specs.last.labelFor('ja'), '反転');
    expect(exEditCurveIdsOf(m.id, m.exedit), ['plugin:sample.exe/bounce']);
  });
}
