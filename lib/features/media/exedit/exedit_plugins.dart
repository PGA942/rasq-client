import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show Matrix4, Size;

import '../../plugins/slot_plugins.dart' show SlotPlugin;
import 'exedit_effects.dart';
import 'exedit_render.dart';

/// **ExE プラグイン**の読み方と呼び方 (D-718、契約は rasq-sdk-sample の docs/slots.md の `exedit`)。
///
/// マニフェストの `exedit`(配列)に効果を宣言する。権限は要らない(計算だけ)。
///
/// ```json
/// "exedit": [
///   {"id": "bounce", "kind": "curve", "label": {"ja": "はずむ", "en": "Bounce"}},
///   {"id": "glow", "kind": "pixel", "label": "Glow", "shaders": ["edge", "noise"],
///    "params": [{"name": "strength", "label": "強さ", "min": 0, "max": 1, "value": 0.5}]},
///   {"id": "invert", "kind": "pixel", "wasm": true, "label": "Invert"}
/// ]
/// ```
///
/// - `kind`:
///   - `curve`: 読み込み時に `exedit.curve({id, samples})` を 1 回呼ぶ。返りは `{values: [0〜1 …]}`(samples 個)。
///     ホストはこの表を補間して、パラメーターの変化に使う。
///   - `pixel` + `shaders`: (A) ホストに組み込んだシェーダー(`edge` / `noise`)を、この順・このパラメーターで重ねる。
///     見本でも効く。
///   - `pixel` + `wasm: true`: (B) 書き出しのフレームごとに `exedit.pixels({id, width, height, rgba(base64), params, time})`
///     を呼ぶ。返りは `{rgba: base64}`(同じ大きさ)。見本では効かない。
///   - `transform`: `exedit.transform({id, width, height, params, time})` → `{matrix: [16 個、列優先]}`(画面の画素の座標に
///     かける)。見本では 0.1 秒ごとに聞いて、届いたものを使う。
///   - `shape`: `exedit.shape({id, width, height, params, time})` → `{ops: [{op: fan|circle|rect|line, …, color, stroke}]}`
///     (座標は画面の割合、半径は短い辺の割合、角度は度、[ExEditDrawOp])。図形のオブジェクトの中身になる。
/// - id はホストの中では `plugin:<プラグインの id>/<効果の id>`。
String exEditPluginSpecId(String pluginId, String id) => 'plugin:$pluginId/$id';

/// マニフェストの `exedit` → 効果の宣言(形の合わないものは捨てる)。
List<ExEditEffectSpec> exEditSpecsOf(String pluginId, List<Map<String, Object?>> decls) => [
      for (final d in decls)
        if (d['id'] is String && (d['id'] as String).isNotEmpty)
          if (_kindOf(d['kind']) case final kind?)
            ExEditEffectSpec(
              id: exEditPluginSpecId(pluginId, d['id'] as String),
              kind: kind,
              label: _label(d['label'], d['id'] as String),
              pluginId: pluginId,
              shaders: [
                for (final s in (d['shaders'] as List? ?? const [])) ?ExEditShader.values.asNameMap()['$s'],
              ],
              wasmPixels: kind == ExEditEffectKind.pixel && d['wasm'] == true,
              params: [
                for (final p in (d['params'] as List? ?? const []))
                  if (p is Map && p['name'] is String)
                    () {
                      final min = (p['min'] as num?)?.toDouble() ?? 0;
                      final max = (p['max'] as num?)?.toDouble() ?? 1;
                      final lo = min < max ? min : max, hi = min < max ? max : min;
                      return ExEditParamSpec(p['name'] as String,
                          label: _label(p['label'], p['name'] as String), min: lo, max: hi == lo ? lo + 1 : hi, value: ((p['value'] as num?)?.toDouble() ?? lo).clamp(lo, hi == lo ? lo + 1 : hi), integer: p['integer'] == true);
                    }(),
              ],
            ),
    ];

/// カーブの id(マニフェストの `kind: curve`)。
List<String> exEditCurveIdsOf(String pluginId, List<Map<String, Object?>> decls) => [
      for (final d in decls)
        if (d['kind'] == 'curve' && d['id'] is String) exEditPluginSpecId(pluginId, d['id'] as String),
    ];

ExEditEffectKind? _kindOf(Object? k) => switch (k) {
      'transform' => ExEditEffectKind.transform,
      'pixel' => ExEditEffectKind.pixel,
      'shape' => ExEditEffectKind.shape,
      _ => null, // curve は効果ではない(カーブの表)
    };

Map<String, String> _label(Object? v, String fallback) => switch (v) {
      final String s => {'ja': s, 'en': s},
      final Map m => {for (final e in m.entries) if (e.value is String) '${e.key}': e.value as String},
      _ => {'ja': fallback, 'en': fallback},
    };

/// プラグインのカーブを表にする(`exedit.curve` を 1 回ずつ)。読めないものは入れない。
Future<Map<String, List<double>>> loadExEditCurves(List<SlotPlugin> plugins, {int samples = 64}) async {
  final out = <String, List<double>>{};
  for (final p in plugins) {
    for (final d in p.manifest.exedit) {
      if (d['kind'] != 'curve' || d['id'] is! String) continue;
      final v = await p.value('exedit.curve', {'id': d['id'], 'samples': samples});
      final values = [for (final x in (v?['values'] as List? ?? const [])) if (x is num) x.toDouble().clamp(-1.0, 2.0)];
      if (values.length >= 2) out[exEditPluginSpecId(p.manifest.id, d['id'] as String)] = values;
    }
  }
  return out;
}

/// プラグインに頼む口((B) 画面効果・変形・図形)。
class SlotExEditHooks implements ExEditPluginHooks {
  SlotExEditHooks(this.plugins);
  final List<SlotPlugin> plugins;

  @override
  Future<Uint8List?> pixels(ExEditEffectSpec spec, Uint8List rgba, int width, int height, Map<String, double> params, double time) async {
    final plugin = plugins.where((p) => p.manifest.id == spec.pluginId).firstOrNull;
    if (plugin == null) return null;
    final id = spec.id.split('/').last;
    final v = await plugin.value('exedit.pixels', {'id': id, 'width': width, 'height': height, 'rgba': base64Encode(rgba), 'params': params, 'time': time});
    final out = v?['rgba'];
    if (out is! String) return null;
    try {
      final bytes = base64Decode(out);
      return bytes.length == width * height * 4 ? bytes : null;
    } on FormatException catch (e) {
      debugPrint('exedit: ${spec.id} pixels: $e');
      return null;
    }
  }

  SlotPlugin? _pluginOf(ExEditEffectSpec spec) => plugins.where((p) => p.manifest.id == spec.pluginId).firstOrNull;

  @override
  Future<Matrix4?> transform(ExEditEffectSpec spec, Size size, Map<String, double> params, double time) async {
    final plugin = _pluginOf(spec);
    if (plugin == null) return null;
    final v = await plugin.value('exedit.transform', {'id': spec.id.split('/').last, 'width': size.width, 'height': size.height, 'params': params, 'time': time});
    final m = [for (final x in (v?['matrix'] as List? ?? const [])) if (x is num) x.toDouble()];
    return m.length == 16 && m.every((x) => x.isFinite) ? Matrix4.fromList(m) : null;
  }

  @override
  Future<List<ExEditDrawOp>?> shape(ExEditEffectSpec spec, Size size, Map<String, double> params, double time) async {
    final plugin = _pluginOf(spec);
    if (plugin == null) return null;
    final v = await plugin.value('exedit.shape', {'id': spec.id.split('/').last, 'width': size.width, 'height': size.height, 'params': params, 'time': time});
    final ops = [for (final o in (v?['ops'] as List? ?? const []).take(256)) ?ExEditDrawOp.fromJson(o)];
    return ops;
  }
}
