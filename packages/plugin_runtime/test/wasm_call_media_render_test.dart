import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_runtime/plugin_runtime.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

/// `call` のたびに [requests] を順に host_fn へ投げ、最後の応答を返すゲスト(WAT。wasmi はそのまま読める)。
Uint8List _guest(List<Map<String, Object?>> requests) {
  final datas = StringBuffer();
  final calls = StringBuffer();
  var off = 0;
  for (final r in requests) {
    final bytes = utf8.encode(jsonEncode(r));
    final esc = bytes.map((b) => '\\${b.toRadixString(16).padLeft(2, '0')}').join();
    datas.writeln('(data (i32.const $off) "$esc")');
    calls.writeln('(local.set \$r (call \$host (i32.const $off) (i32.const ${bytes.length})))');
    off += bytes.length;
  }
  return utf8.encode('(module (import "rasq" "host_fn" (func \$host (param i32 i32) (result i64))) (memory (export "memory") 2) $datas '
      '(global \$bump (mut i32) (i32.const 65536)) '
      '(func (export "alloc") (param \$n i32) (result i32) (local \$p i32) (local.set \$p (global.get \$bump)) '
      '(global.set \$bump (i32.add (global.get \$bump) (local.get \$n))) (local.get \$p)) '
      '(func (export "dealloc") (param i32 i32)) '
      '(func (export "call") (param i32 i32 i32 i32 i32 i32) (result i64) (local \$r i64) $calls (local.get \$r)))');
}

Map<String, Object?> _req(String fn, Map<String, Object?> args) => {'schema': 'rasq.hostfn/1', 'callId': 'c', 'fn': fn, 'args': args};

const _echoLib = r'(module (memory (export "memory") 1) (global $bump (mut i32) (i32.const 1024)) '
    r'(func (export "alloc") (param $n i32) (result i32) (local $p i32) (local.set $p (global.get $bump)) '
    r'(global.set $bump (i32.add (global.get $bump) (local.get $n))) (local.get $p)) '
    r'(func (export "dealloc") (param i32 i32)) '
    r'(func (export "echo") (param $p i32) (param $n i32) (result i64) '
    r'(i64.or (i64.shl (i64.extend_i32_u (local.get $p)) (i64.const 32)) (i64.extend_i32_u (local.get $n)))))';

const _wgsl = '@group(0) @binding(0) var<storage, read> input: array<u32>;\n'
    '@group(0) @binding(1) var<storage, read_write> output: array<u32>;\n'
    '@compute @workgroup_size(8, 8) fn main(@builtin(global_invocation_id) id: vec3<u32>) {\n'
    '  if (id.x >= input[1] || id.y >= input[2]) { return; }\n'
    '  output[id.y * input[1] + id.x] = pack4x8unorm(vec4<f32>(f32(input[0]) / 255.0, 0.0, 1.0, 1.0));\n'
    '}';

/// 契約 v0.32 (D-923): wasm.call のライブラリと media.render.* の配線。
void main() {
  group('Dart の host_fn(ランタイムが短絡しなかったとき)', () {
    String code(String fn, Map<String, Object?> args) {
      final env = RasqHostEnvironment();
      final r = jsonDecode(env.dispatch(jsonEncode(_req(fn, args)))) as Map;
      return '${(r['error'] as Map)['code']}';
    }

    test('wasm.call: 登録していない lib は E02、子プラグインは未配線の E01', () {
      expect(code('wasm.call', {'lib': 'x', 'fn': 'f'}), 'E02');
      expect(code('wasm.call', {'plugin': 'a.b', 'fn': 'f'}), 'E01');
    });

    test('media.render.* はネイティブのランタイムが要る(E01)', () {
      for (final fn in RasqHostFns.mediaRenderFns) {
        expect(code(fn, const {}), 'E01', reason: fn);
      }
    });
  });

  group('ワーカー', () {
    test('addLibs → wasm.call はワーカーのランタイムの中で答える', () async {
      final w = await WasmPluginWorker.spawn(WasmWorkerConfig(wasmBytes: _guest([_req('wasm.call', {'lib': 'echo', 'fn': 'echo', 'args': {'n': 3}})])));
      addTearDown(w.dispose);
      final rejected = await w.addLibs([
        WasmLibSpec(name: 'echo', wasm: utf8.encode(_echoLib), exports: const ['echo']),
        WasmLibSpec(name: 'broken', wasm: Uint8List.fromList([0, 1, 2]), exports: const ['f']),
      ]);
      expect(rejected, ['broken']);
      final r = jsonDecode(await w.call(fn: 'go', argsJson: '{}', callId: 'x')) as Map;
      expect(r['ok'], isTrue, reason: '$r');
      expect((r['value'] as Map)['value'], {'n': 3});
    });

    test('openMediaRender → コマがメインへ届く(gpu_ml の門、GPU が無ければ飛ばす)', () async {
      final requests = [
        _req('media.render.begin', {'width': 32, 'height': 16, 'fps': 20, 'wgsl': _wgsl, 'token': 'tok'}),
        _req('media.render.frame', {'session': 1, 'count': 3}),
        _req('media.render.finish', {'session': 1}),
      ];
      // gpu_ml が無いと開いても E01。
      final closed = await WasmPluginWorker.spawn(WasmWorkerConfig(wasmBytes: _guest(requests), gpuCompute: true));
      addTearDown(closed.dispose);
      await closed.openMediaRender();
      final c = jsonDecode(await closed.call(fn: 'go', argsJson: '{}', callId: 'x')) as Map;
      expect(c['ok'], isFalse);

      final w = await WasmPluginWorker.spawn(WasmWorkerConfig(wasmBytes: _guest(requests), gpuCompute: true, permissions: const {RasqPermissions.gpuMl}));
      addTearDown(w.dispose);
      final events = <Map<String, Object?>>[];
      w.frameEvents.listen(events.add);
      await w.openMediaRender();
      final r = jsonDecode(await w.call(fn: 'go', argsJson: '{}', callId: 'x')) as Map;
      if (r['ok'] != true && '${r['error']}'.contains('no gpu adapter')) {
        markTestSkipped('no gpu adapter');
        return;
      }
      expect(r['ok'], isTrue, reason: '$r');
      await pumpEventQueue();
      expect(events.map((e) => e['event']), ['begin', 'frame', 'frame', 'frame', 'finish']);
      expect((events.first['spec'] as Map)['token'], 'tok');
      final last = events[3]['rgba'] as Uint8List;
      expect(last.length, 32 * 16 * 4);
      expect(last.sublist(0, 4), [2, 0, 255, 255]);
    });
  });
}
