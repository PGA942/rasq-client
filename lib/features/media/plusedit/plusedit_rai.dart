import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'plusedit_audio.dart' show plusEditIsAudioShape;
import 'plusedit_effects.dart' show PlusEditEffectKind, plusEditBuiltinEffects;
import 'plusedit_model.dart';

final plusEditRaiEditorsProvider = Provider<PlusEditRaiEditors>(
  (ref) => PlusEditRaiEditors(),
);

/// Contains only mounted editors. Every request resolves the current editor
/// again so changes never target a project that has already been closed.
class PlusEditRaiEditors {
  final _editors = <Object, PlusEditRaiEditor? Function()>{};

  void register(Object owner, PlusEditRaiEditor? Function() editor) =>
      _editors[owner] = editor;
  void unregister(Object owner) => _editors.remove(owner);

  PlusEditRaiEditor? get current {
    for (final read in _editors.values.toList().reversed) {
      final editor = read();
      if (editor != null) return editor;
    }
    return null;
  }
}

class PlusEditRaiEditor {
  const PlusEditRaiEditor({
    required this.project,
    required this.selected,
    required this.at,
    required this.seek,
    required this.select,
    required this.update,
    required this.newId,
    this.audioObjectName = 'Audio',
  });

  final PlusEditProject project;
  final String? selected;
  final Duration at;
  final void Function(Duration) seek;
  final void Function(String) select;
  final void Function(PlusEditProject) update;

  /// 新しいオブジェクトの id(RAi が置くとき、D-962)。
  final String Function() newId;

  /// 自動配置で置く音声のオブジェクトの名前 (D-961)。
  final String audioObjectName;
}

// ── RAi から編集する (D-962) ─────────────────────────────────────
//
// ユーザー指定 2026-12-17「PlusEdit の RAi 経由編集の仕組み」: これまでの読む / 位置 / 選ぶ / 動かす / 端の調整
// (exedit.get / seek / select / move / trim)に、置く・消す・値を変える・音声の自動配置を足す。画面の操作と同じ
// [PlusEditProject] の変更だけを使う(重なる所には置かない・範囲の外の値は丸める)。実行は RAi の「変える関数」
// (`raiMutatingFunctions`)なので、他人の文が混ざった返事からはユーザーの「実行する」を待つ。

/// RAi が置けるオブジェクトの種類。
const plusEditRaiAddKinds = ['shape', 'audio', 'filter', 'group'];

/// 置ける図形の中身(組み込みの図形と音声のオブジェクト)。
List<String> get plusEditRaiShapeIds => [for (final s in plusEditBuiltinEffects) if (s.kind == PlusEditEffectKind.shape) s.id];

/// オブジェクトの値で RAi が変えられるもの と その範囲。
const plusEditRaiFields = <String, (double, double)>{
  'opacity': (0, 1),
  'x': (-2, 2),
  'y': (-2, 2),
  'scale': (0.01, 20),
  'volume': (0, 2),
  'rotation': (-360, 360),
};

/// [kind] のオブジェクトを [at] から [length](既定 3 秒、音声は鳴っている音声の残り)置く。[layer](0 始まり)から
/// 空いた所を探す。置けなければ null。
({PlusEditProject project, String id})? plusEditRaiAdd(
  PlusEditProject p, {
  required String kind,
  String? shape,
  required Duration at,
  Duration? length,
  int layer = 0,
  required String Function() newId,
  required String name,
}) {
  if (!plusEditRaiAddKinds.contains(kind) || at < Duration.zero) return null;
  final spec = switch (kind) {
    'shape' => shape == null || shape.isEmpty ? 'fan' : shape,
    'audio' => shape == null || shape.isEmpty ? 'audioWave' : shape,
    _ => null,
  };
  if (spec != null) {
    if (!plusEditRaiShapeIds.contains(spec)) return null;
    if (kind == 'audio' && !plusEditIsAudioShape(spec)) return null;
  }
  var len = length ?? const Duration(seconds: 3);
  if (length == null && kind == 'audio') {
    final sound = p.objects.where((o) => (o.kind == PlusEditKind.audio || o.kind == PlusEditKind.video) && o.start <= at && at < o.end).firstOrNull;
    if (sound != null) len = sound.end - at;
  }
  if (len <= Duration.zero || len > const Duration(hours: 6)) return null;
  var l = math.max(0, layer);
  while (!p.isFree(l, at, len)) {
    l++;
    if (l > 200) return null;
  }
  final id = newId();
  final o = PlusEditObject(
    id: id,
    kind: switch (kind) { 'filter' => PlusEditKind.filter, 'group' => PlusEditKind.group, _ => PlusEditKind.shape },
    layer: l,
    start: at,
    length: len,
    name: name,
    groupLayers: kind == 'group' ? 3 : 1,
    effects: [if (spec != null) PlusEditEffect(id: newId(), spec: spec)],
  );
  return (project: p.add(o), id: id);
}

/// オブジェクトの値 ([plusEditRaiFields]) か、図形の中身のパラメーター(`param.<名前>`、宣言の範囲に丸める)を変える。
/// 変えられなければ null。
PlusEditProject? plusEditRaiSet(PlusEditProject p, String id, String key, double value) {
  final o = p.byId(id);
  if (o == null || value.isNaN || value.isInfinite) return null;
  final field = plusEditRaiFields[key];
  if (field != null) {
    final v = value.clamp(field.$1, field.$2).toDouble();
    return p.replace(switch (key) {
      'opacity' => o.copyWith(opacity: v),
      'x' => o.copyWith(x: v),
      'y' => o.copyWith(y: v),
      'scale' => o.copyWith(scale: v),
      'volume' => o.copyWith(volume: v),
      _ => o.copyWith(rotation: v),
    });
  }
  if (!key.startsWith('param.')) return null;
  final name = key.substring('param.'.length);
  for (final (i, e) in o.effects.indexed) {
    final spec = plusEditBuiltinEffects.where((s) => s.id == e.spec).firstOrNull;
    final ps = spec?.params.where((x) => x.name == name).firstOrNull;
    if (ps == null) continue;
    var v = value.clamp(ps.min, ps.max).toDouble();
    if (ps.integer || ps.toggle) v = v.roundToDouble();
    final effects = [...o.effects]..[i] = e.withParam(name, PlusEditParam(v));
    return p.replace(o.copyWith(effects: effects));
  }
  return null;
}

/// exedit.get の 1 行(中身の図形と名前も添える)。
String plusEditRaiLine(PlusEditObject o) {
  final shape = o.effects.where((e) => plusEditRaiShapeIds.contains(e.spec)).firstOrNull?.spec;
  return 'id=${o.id} kind=${o.kind.name}${shape == null ? '' : ' shape=$shape'} layer=${o.layer + 1} start_ms=${o.start.inMilliseconds} end_ms=${o.end.inMilliseconds} name=${o.name.replaceAll(RegExp(r'\s+'), ' ')}';
}
