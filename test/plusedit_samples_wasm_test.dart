import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_runtime/plugin_runtime.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_effects.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_plugins.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_render.dart';
import 'package:rasq_client/features/plugins/slot_plugins.dart' show SlotManifest;
import 'package:rasq_plugin_api/rasq_plugin_api.dart' show RasqHostFns;

// D-720: 同梱の ExE サンプル(assets/plugins/exedit_samples.wasm)を本物の wasm で呼ぶ。
void main() {
  final wasm = File('assets/plugins/exedit_samples.wasm').readAsBytesSync();
  late WasmPluginController c;
  late SlotManifest manifest;

  setUpAll(() {
    final probe = WasmPluginController(wasmBytes: wasm)..load();
    final m = (probe.invoke('plugin.manifest')['value'] as Map).cast<String, Object?>();
    probe.dispose();
    manifest = SlotManifest.fromJson(m);
    final budget = fuelBudgetFor(permissions: const {}, slots: manifest.slots.toSet());
    expect(budget, fuelBudgetFor(permissions: const {}, slots: const {kComposerMediaSlot}), reason: 'exedit は画像を扱う予算');
    c = WasmPluginController(wasmBytes: wasm, env: RasqHostEnvironment(permissions: const {}, onFow: (_, _) => const {}, appFns: RasqHostFns.appFns, onAppFn: (_, _) {}), fuelPerCall: budget)..load();
  });
  tearDownAll(() => c.dispose());

  Map<String, dynamic> call(String fn, Map<String, Object?> args) {
    final r = c.invoke(fn, args);
    expect(r['ok'], isTrue, reason: '$fn: $r');
    return (r['value'] as Map).cast<String, dynamic>();
  }

  test('マニフェスト: exedit のスロット、5 つの見本(カーブ 6 本)', () {
    expect(manifest.slots, contains('exedit'));
    final specs = plusEditSpecsOf(manifest.id, manifest.exedit);
    expect(specs.map((s) => s.id.split('/').last), ['rotate3d', 'edge', 'noise', 'noise-wasm', 'fan']);
    expect(specs.firstWhere((s) => s.id.endsWith('/edge')).shaders, [PlusEditShader.edge]);
    expect(specs.firstWhere((s) => s.id.endsWith('/noise-wasm')).wasmPixels, isTrue);
    expect(plusEditCurveIdsOf(manifest.id, manifest.exedit).length, 6);
  });

  test('カーブ: 表は 0 で始まり 1 で終わる、加速度は 2 乗', () {
    final v = (call('exedit.curve', {'id': 'accel', 'samples': 5})['values'] as List).cast<num>();
    expect(v, [0, 0.0625, 0.25, 0.5625, 1]);
    final b = (call('exedit.curve', {'id': 'bounce', 'samples': 33})['values'] as List).cast<num>();
    expect((b.first, b.last), (0, 1));
  });

  test('3D 回転: 16 個の行列、角度なしで遠近なしなら単位', () {
    final m = (call('exedit.transform', {'id': 'rotate3d', 'width': 100, 'height': 50, 'params': {'rx': 0, 'ry': 0, 'rz': 0, 'perspective': 0}, 'time': 0})['matrix'] as List).cast<num>();
    expect(m.map((x) => x.toDouble()), Matrix4.identity().storage.toList());
  });

  test('扇形: fan の命令、ホストの描く命令として読める', () {
    final ops = call('exedit.shape', {'id': 'fan', 'width': 100, 'height': 100, 'params': {'angle': 90, 'rotation': 0}, 'time': 0})['ops'] as List;
    final op = PlusEditDrawOp.fromJson(ops.single)!;
    expect(op.op, 'fan');
    expect(op.v['sweep'], 90);
  });

  test('ノイズ(wasm・B の口): 同じ大きさの RGBA を返す', () {
    final rgba = Uint8List.fromList(List.filled(8 * 8 * 4, 120));
    final out = base64Decode(call('exedit.pixels', {'id': 'noise-wasm', 'width': 8, 'height': 8, 'rgba': base64Encode(rgba), 'params': {'amount': 0.5}, 'time': 0.5})['rgba'] as String);
    expect(out.length, rgba.length);
    expect(out, isNot(equals(rgba)));
  });
}
