import 'dart:math' as math;
import 'dart:ui' show Color, Offset, Rect, Size;

import 'package:flutter/foundation.dart';
import 'package:pro_video_editor/pro_video_editor.dart' as pve;

import 'plusedit_effects.dart';

/// **PlusEdit モード** (D-713、ユーザー指定 2026-11-26「オブジェクト毎(動画オブジェクトは音声と動画本体に分離)にレイヤー分けして、
/// 効果を追加していく感じ(AviUtl(2 じゃない方)に近い)」)の編集の中身。
///
/// - タイムラインは**レイヤー**(1 から、番号の大きいものが上に描かれる)と時間。**オブジェクト**はどこかのレイヤーの
///   ある時間に置く: 動画 / 音声 / フィルタ(下のレイヤーの見た目に、その時間だけ色の補正をかける)。
/// - 動画オブジェクトは**音声を分離**できる(動画は無音になり、同じ時間の音声オブジェクトが下のレイヤーにできる)。
/// - 効果: 動画 = 透明度・位置と大きさ・クロマキー・音量 / 音声 = 音量 / フィルタ = 明るさ・コントラスト・彩度。
///   シーン全体のぼかし。
/// - 書き出しは pro_video_editor の合成([toRenderData]): 動画は 1 つずつレイヤー(透明度とクロマキーをオブジェクトごとに)、
///   音声は音声トラック、フィルタは時間つきの色の補正。

/// オブジェクトの種類。図形 = 中身を図形の効果(扇形など)で描く。グループ = 下のレイヤーへ配下の効果をまとめてかける (D-715)。
/// [image] = 絵(通常の編集で置いたステッカー・ノートなどを 1 枚ずつ、D-767)。[paint] / [text] = 通常の編集で描いた線 / テキスト・
/// 絵文字を、絵にせずそのまま(D-774、pro_image_editor のレイヤーのデータで描く)。
enum PlusEditKind { video, audio, filter, shape, group, image, paint, text }

/// 変化の中間点 (D-732): オブジェクトの中での位置 [t](0〜1、両端は除く)と、そこでの値。[curve] = この点から次の点までの変化のしかた。
@immutable
class PlusEditKey {
  const PlusEditKey(this.t, this.value, {this.curve = 'linear'});
  final double t;
  final double value;
  final String curve;

  PlusEditKey copyWith({double? t, double? value, String? curve}) => PlusEditKey(t ?? this.t, value ?? this.value, curve: curve ?? this.curve);

  @override
  bool operator ==(Object other) => other is PlusEditKey && other.t == t && other.value == value && other.curve == curve;
  @override
  int get hashCode => Object.hash(t, value, curve);
}

/// 区間 (D-732): [t0]〜[t1] で [from] → [to]、[curve] で変わる。[index] = 何番目の区間か(0 から)。
typedef PlusEditSegment = ({int index, double t0, double t1, double from, double to, String curve});

/// 効果のパラメーター (D-715): 始めと終わりの値と、変化のしかた(カーブ)。[animated] でなければ [start] だけ。
/// 中間点 (D-732、ユーザー指定 2026-11-27「変化 & トランジションプラグインに中間点を追加 / 削除」): [mids] で区間に分け、
/// 区間ごとに変化のしかたを持つ(最初の区間は [curve]、次からはその区間の始まりの点の [PlusEditKey.curve])。
@immutable
class PlusEditParam {
  const PlusEditParam(this.start, {double? end, this.curve = 'linear', this.animated = false, this.mids = const []}) : end = end ?? start;
  final double start;
  final double end;
  final String curve;
  final bool animated;

  /// 中間点(位置の順)。
  final List<PlusEditKey> mids;

  /// 区間(中間点が無ければ 1 つ)。
  List<PlusEditSegment> get segments {
    final pts = <(double, double, String)>[(0, start, curve), for (final k in mids) (k.t, k.value, k.curve), (1, end, 'linear')];
    return [
      for (var i = 0; i < pts.length - 1; i++) (index: i, t0: pts[i].$1, t1: pts[i + 1].$1, from: pts[i].$2, to: pts[i + 1].$2, curve: pts[i].$3),
    ];
  }

  /// オブジェクトの中での進み [progress](0〜1)での値。
  double valueAt(double progress, {Map<String, List<double>> curves = const {}}) {
    if (!animated) return start;
    final x = progress.clamp(0.0, 1.0);
    final segs = segments;
    final s = segs.firstWhere((s) => x <= s.t1, orElse: () => segs.last);
    final span = s.t1 - s.t0;
    final local = span <= 0 ? 1.0 : (x - s.t0) / span;
    return s.from + (s.to - s.from) * plusEditCurve(s.curve, local, tables: curves);
  }

  /// 値をみな [k] 倍に(画素で見せるとき、D-781)。
  PlusEditParam scaledBy(double k) => k == 1 ? this : copyWith(start: start * k, end: end * k, mids: [for (final m in mids) m.copyWith(value: m.value * k)]);

  PlusEditParam copyWith({double? start, double? end, String? curve, bool? animated, List<PlusEditKey>? mids}) =>
      PlusEditParam(start ?? this.start, end: end ?? this.end, curve: curve ?? this.curve, animated: animated ?? this.animated, mids: mids ?? this.mids);

  /// 区間 [index] の始まり / 終わりの値と変化のしかたを変える(始まり = 前の区間の終わりでもある)。
  PlusEditParam withSegment(int index, {double? from, double? to, String? curve}) {
    var p = this;
    if (from != null) p = index == 0 ? p.copyWith(start: from) : p._setMid(index - 1, (k) => k.copyWith(value: from));
    if (to != null) p = index == mids.length ? p.copyWith(end: to) : p._setMid(index, (k) => k.copyWith(value: to));
    if (curve != null) p = index == 0 ? p.copyWith(curve: curve) : p._setMid(index - 1, (k) => k.copyWith(curve: curve));
    return p;
  }

  /// 区間 [index] の終わりの位置を動かす(最後の区間は動かせない)。前後の点の間に収める。
  PlusEditParam withBoundary(int index, double t) {
    if (index >= mids.length) return this;
    final lo = index == 0 ? 0.0 : mids[index - 1].t;
    final hi = index + 1 < mids.length ? mids[index + 1].t : 1.0;
    return _setMid(index, (k) => k.copyWith(t: t.clamp(lo + 0.01, hi - 0.01).toDouble()));
  }

  /// 区間 [index] を真ん中で分ける(中間点を足す)。値はそこでのいまの値、変化のしかたは区間のものを引き継ぐ。
  PlusEditParam splitSegment(int index, {Map<String, List<double>> curves = const {}}) {
    final s = segments[index];
    final t = (s.t0 + s.t1) / 2;
    final v = copyWith(animated: true).valueAt(t, curves: curves);
    final next = [...mids]..insert(index, PlusEditKey(t, v, curve: s.curve));
    return copyWith(mids: next, animated: true);
  }

  /// 区間 [index] の終わりの中間点を消す(最後の区間には無い)。
  PlusEditParam removeMid(int index) => index >= mids.length ? this : copyWith(mids: [...mids]..removeAt(index));

  /// 位置 [t] に中間点を足す(その位置のいまの値で)。両端と、すでにある点のすぐ近くには足さない。
  PlusEditParam addMidAt(double t, {Map<String, List<double>> curves = const {}}) {
    if (t <= 0.01 || t >= 0.99 || mids.any((k) => (k.t - t).abs() < 0.01)) return this;
    final v = copyWith(animated: true).valueAt(t, curves: curves);
    final i = mids.indexWhere((k) => k.t > t);
    final at = i < 0 ? mids.length : i;
    final segCurve = segments[at].curve;
    return copyWith(mids: [...mids]..insert(at, PlusEditKey(t, v, curve: segCurve)), animated: true);
  }

  /// オブジェクトの制御点 [points] に揃える(変化させ始めたとき): 足りない点は、そこでのいまの値で足し、無い点は消す。
  PlusEditParam syncedTo(List<double> points, {Map<String, List<double>> curves = const {}}) {
    var p = this;
    for (final k in mids) {
      if (!points.any((t) => (t - k.t).abs() < 0.005)) p = p.copyWith(mids: [for (final x in p.mids) if (x != k) x]);
    }
    for (final t in points) {
      if (!p.mids.any((k) => (k.t - t).abs() < 0.005)) p = p.addMidAt(t, curves: curves);
    }
    return p;
  }

  PlusEditParam _setMid(int i, PlusEditKey Function(PlusEditKey) f) => copyWith(mids: [for (var j = 0; j < mids.length; j++) j == i ? f(mids[j]) : mids[j]]);
}

/// オブジェクトの配下の効果 1 つ (D-715、AviUtl の「フィルタ効果」)。[spec] = 組み込み(`rotate3d` など)かプラグイン(`plugin:…`)。
@immutable
class PlusEditEffect {
  const PlusEditEffect({required this.id, required this.spec, this.enabled = true, this.params = const {}});
  final String id;
  final String spec;
  final bool enabled;
  final Map<String, PlusEditParam> params;

  PlusEditEffect copyWith({bool? enabled, Map<String, PlusEditParam>? params}) => PlusEditEffect(id: id, spec: spec, enabled: enabled ?? this.enabled, params: params ?? this.params);

  PlusEditEffect withParam(String name, PlusEditParam p) => copyWith(params: {...params, name: p});

  /// [specOf] の宣言の既定値で埋めて、進み [progress] での値。
  Map<String, double> valuesAt(double progress, PlusEditEffectSpec? spec, {Map<String, List<double>> curves = const {}}) => {
        for (final ps in spec?.params ?? const <PlusEditParamSpec>[]) ps.name: ps.value,
        for (final e in params.entries) e.key: e.value.valueAt(progress, curves: curves),
      };
}

/// 連番の絵のコマのファイル (D-770): `<フォルダ>/f<番号 6 桁>.png`。
String plusEditSequenceFrame(String dir, int index) => '$dir/f${index.toString().padLeft(6, '0')}.png';

/// 通常の編集で置いたレイヤー 1 つ (D-767): 絵のファイル、見た目の大きさ(回転を含む外枠、編集の画面の論理の大きさ)、
/// 中心からのずれ(同じ座標)。
@immutable
class PlusEditLayerImport {
  const PlusEditLayerImport({this.path, required this.size, required this.offset, this.name = '', this.kind = PlusEditKind.image, this.data, this.rotation = 0, this.flipX = false, this.flipY = false});
  final String? path;
  final Size size;
  final Offset offset;
  final String name;

  /// [PlusEditKind.image](絵、回転は焼き込み済み)か、[PlusEditKind.paint] / [PlusEditKind.text](D-774: [data] で描く。[size] は回す前の
  /// 中身の大きさ、[rotation] は度)。
  final PlusEditKind kind;
  final Map<String, Object?>? data;
  final double rotation;
  final bool flipX;
  final bool flipY;
}

/// 通常の編集のレイヤーを PlusEdit の絵のオブジェクトに (D-767、ユーザー指定 2026-11-29「通常編集画面で追加されたオブジェクトに
/// ついても PlusEdit に持ってくる」)。[reference] = 編集の画面で絵(動画)が出ていた大きさ(レイヤーの座標の基準、中心が原点)。
/// 位置・大きさは、画面の縦横比の枠([PlusEditObject.rectAt])に絵を収めたときに、元と同じ場所・大きさになるように決める。
/// レイヤーは [firstLayer] から 1 つずつ上へ、どれも [start] から [length] の間。
List<PlusEditObject> plusEditObjectsFromLayers(List<PlusEditLayerImport> layers, {required Size reference, required int firstLayer, required Duration start, required Duration length, required String Function() newId}) {
  if (reference.width <= 0 || reference.height <= 0) return const [];
  return [
    for (var i = 0; i < layers.length; i++)
      if (layers[i].size.width > 0 && layers[i].size.height > 0)
        () {
          final l = layers[i];
          final s = math.max(l.size.width / reference.width, l.size.height / reference.height);
          final cx = 0.5 + l.offset.dx / reference.width, cy = 0.5 + l.offset.dy / reference.height;
          return PlusEditObject(
            id: newId(),
            kind: l.kind,
            layer: firstLayer + i,
            start: start,
            length: length,
            path: l.path,
            name: l.name,
            x: cx - s / 2,
            y: cy - s / 2,
            scale: s,
            rotation: l.rotation,
            flipX: l.flipX,
            flipY: l.flipY,
            data: l.data,
            contentSize: l.kind == PlusEditKind.image ? null : l.size,
          );
        }(),
  ];
}

@immutable
class PlusEditObject {
  const PlusEditObject({
    required this.id,
    required this.kind,
    required this.layer,
    required this.start,
    required this.length,
    this.path,
    this.name = '',
    this.sourceIn = Duration.zero,
    this.sourceLength,
    this.opacity = 1,
    this.x = 0,
    this.y = 0,
    this.scale = 1,
    this.volume = 1,
    this.audioSplit = false,
    this.linkId,
    this.chromaKey,
    this.brightness = 0,
    this.contrast = 0,
    this.saturation = 0,
    this.speed = 1,
    this.effects = const [],
    this.groupLayers = 1,
    this.points = const [],
    this.props = const {},
    this.sequenceFps,
    this.rotation = 0,
    this.flipX = false,
    this.flipY = false,
    this.data,
    this.contentSize,
  });

  final String id;
  final PlusEditKind kind;

  /// レイヤー(0 から。画面では 1 から)。番号の大きいものが上。
  final int layer;

  /// タイムラインの上の始まりと長さ。
  final Duration start;
  final Duration length;

  /// 素材のファイル(動画 / 音声)。フィルタは null。
  final String? path;
  final String name;

  /// 素材のどこから使うか(切り出しの頭)と、素材の長さ(わかれば)。
  final Duration sourceIn;
  final Duration? sourceLength;

  /// 動画: 透明度(0〜1)、位置(画面の幅 / 高さに対する割合)、大きさ(1 = 画面いっぱい)。
  final double opacity;
  final double x;
  final double y;
  final double scale;

  /// 動画 / 音声: 音量(0〜2)。
  final double volume;

  /// 動画: 音声を分離したか(この動画は無音で書き出す)。
  final bool audioSplit;

  /// 分離した相手(動画 ⇄ 音声)。
  final String? linkId;

  /// 動画: クロマキー(抜く色)。null = 使わない。
  final Color? chromaKey;

  /// フィルタ: 明るさ・コントラスト・彩度(-1〜1)。
  final double brightness;
  final double contrast;
  final double saturation;

  /// 再生速度 (D-714、0.25〜4)。タイムラインの長さ [length] の間に、素材を `length × speed` ぶん使う。
  /// 書き出しでは、合成の前にこの速さで書き出し直した素材を使う([PlusEditProject.speedJobs])。
  final double speed;

  /// 配下の効果(上から順にかける、D-715)。
  final List<PlusEditEffect> effects;

  /// グループ: 下の何レイヤーにかけるか(1〜)。
  final int groupLayers;

  /// 制御点 (D-737、ユーザー指定 2026-11-27「帯の長押しで制御点の追加 / 削除」、AviUtl の中間点): オブジェクトの中の位置(0〜1、
  /// 両端は除く、昇順)。オブジェクトを区間に分け、変化させるパラメーターはどれも同じ点で区切る(点ごとの値は [PlusEditParam.mids])。
  final List<double> points;

  /// 既定のパラメーターの変化 (D-744、ユーザー指定 2026-11-28「動画の長さ / 素材の開始位置以外の、デフォルトのオブジェクトでも
  /// いじれる部分も直す」): 透明度・大きさ・位置・色の補正などを効果のパラメーターと同じく変化させる(制御点の区間も同じ)。
  /// 変化させているものだけを持つ([PlusEditParam.animated])。値そのもの(始め)は [opacity] などの欄。
  final Map<String, PlusEditParam> props;

  /// 連番の絵 (D-770、通常の編集との行き来の透明な焼き込み): 絵のオブジェクトの [path] が `f<番号>.png` の入ったフォルダで、
  /// この速さ(コマ / 秒)で進める。番号は素材の時刻([sourceIn] から)× この速さ。無いコマは描かない。null = 1 枚の絵。
  final double? sequenceFps;

  /// 絵(とベクターのオブジェクト)の向き(度、枠の中心のまわり、時計回り)と反転 (D-773: 通常の編集のレイヤーの回転・反転を
  /// そのまま持つ)。向きは既定のパラメーター `rotation` として変化もさせられる。
  final double rotation;
  final bool flipX;
  final bool flipY;

  /// ベクター (D-774): pro_image_editor のレイヤーのデータ(`{'layer': Layer.toMap()}`)と、その中身の大きさ(回す前、通常の編集の
  /// 画面の論理の大きさ)。枠には、この縦横比で収める。
  final Map<String, Object?>? data;
  final Size? contentSize;

  /// 連番の絵の、タイムラインの時刻 [at] でのコマのファイル(無ければ null)。
  String? sequenceFrameAt(Duration at) {
    final fps = sequenceFps;
    if (fps == null || path == null || at < start || at >= end) return null;
    final i = ((sourceIn + (at - start)).inMicroseconds * fps / 1000000).floor();
    return plusEditSequenceFrame(path!, i);
  }

  /// 既定のパラメーター [name] のいまの値(始め)。
  double baseValue(String name) => switch (name) {
        'opacity' => opacity,
        'scale' => scale,
        'x' => x,
        'y' => y,
        'volume' => volume,
        'brightness' => brightness,
        'contrast' => contrast,
        'saturation' => saturation,
        'speed' => speed,
        'groupLayers' => groupLayers.toDouble(),
        'rotation' => rotation,
        _ => 0,
      };

  /// 既定のパラメーター [name](変化させていなければ値だけ)。
  PlusEditParam param(String name) => props[name] ?? PlusEditParam(baseValue(name));

  /// 進み [progress] での既定のパラメーター [name] の値。
  double propAt(String name, double progress, {Map<String, List<double>> curves = const {}}) {
    final p = props[name];
    return p != null && p.animated ? p.valueAt(progress, curves: curves) : baseValue(name);
  }

  /// 既定のパラメーター [name] を [v] に(値の欄は始め、変化させるなら [props] にも)。
  PlusEditObject withProp(String name, PlusEditParam v) {
    final next = {...props}..remove(name);
    if (v.animated) next[name] = v;
    final base = switch (name) {
      'opacity' => copyWith(opacity: v.start),
      'scale' => copyWith(scale: v.start),
      'x' => copyWith(x: v.start),
      'y' => copyWith(y: v.start),
      'volume' => copyWith(volume: v.start),
      'brightness' => copyWith(brightness: v.start),
      'contrast' => copyWith(contrast: v.start),
      'saturation' => copyWith(saturation: v.start),
      'speed' => copyWith(speed: v.start),
      'groupLayers' => copyWith(groupLayers: v.start.round()),
      _ => this,
    };
    return base.copyWith(props: next);
  }

  /// 区間の数(制御点 + 1)。
  int get segmentCount => points.length + 1;

  /// 区間 [i] の始まりと終わり(0〜1)。
  (double, double) segmentBounds(int i) {
    final k = i.clamp(0, points.length);
    return (k == 0 ? 0.0 : points[k - 1], k == points.length ? 1.0 : points[k]);
  }

  /// 進み [progress] の区間。
  int segmentAt(double progress) {
    var i = 0;
    while (i < points.length && progress >= points[i]) {
      i++;
    }
    return i;
  }

  /// 位置 [t] に制御点を足す: 変化させているパラメーターには、そこでのいまの値の中間点を入れる。両端・すでにある点の近くには足さない。
  PlusEditObject withPoint(double t, {Map<String, List<double>> curves = const {}}) {
    if (t <= 0.01 || t >= 0.99 || points.any((x) => (x - t).abs() < 0.01)) return this;
    return copyWith(
      points: [...points, t]..sort(),
      effects: [
        for (final e in effects)
          e.copyWith(params: {for (final p in e.params.entries) p.key: p.value.animated ? p.value.addMidAt(t, curves: curves) : p.value}),
      ],
      props: {for (final p in props.entries) p.key: p.value.animated ? p.value.addMidAt(t, curves: curves) : p.value},
    );
  }

  /// 制御点 [from] を [to] へ動かす (D-771、ユーザー指定 2026-11-29「制御点を移動させるシステム」): 隣の点・両端を越えない
  /// (0.01 ずつ空ける)。変化させているパラメーターの同じ位置の中間点も一緒に動かす(値はそのまま)。点が無ければそのまま。
  PlusEditObject movePoint(double from, double to, {double tolerance = 0.005}) {
    final i = points.indexWhere((x) => (x - from).abs() <= tolerance);
    if (i < 0) return this;
    final lo = (i == 0 ? 0.0 : points[i - 1]) + 0.01;
    final hi = (i == points.length - 1 ? 1.0 : points[i + 1]) - 0.01;
    if (lo > hi) return this;
    final old = points[i];
    final next = to.clamp(lo, hi).toDouble();
    if (next == old) return this;
    PlusEditParam shift(PlusEditParam p) => p.mids.any((k) => (k.t - old).abs() <= tolerance)
        ? p.copyWith(mids: [for (final k in p.mids) (k.t - old).abs() <= tolerance ? k.copyWith(t: next) : k])
        : p;
    return copyWith(
      points: [for (var j = 0; j < points.length; j++) j == i ? next : points[j]],
      effects: [for (final e in effects) e.copyWith(params: {for (final p in e.params.entries) p.key: shift(p.value)})],
      props: {for (final p in props.entries) p.key: shift(p.value)},
    );
  }

  /// 位置 [t] の制御点(± [tolerance])を消す。パラメーターの同じ位置の中間点も消す。
  PlusEditObject withoutPoint(double t, {double tolerance = 0.01}) {
    final hit = points.where((x) => (x - t).abs() <= tolerance).firstOrNull;
    if (hit == null) return this;
    return copyWith(
      points: [for (final x in points) if (x != hit) x],
      effects: [
        for (final e in effects)
          e.copyWith(params: {
            for (final p in e.params.entries) p.key: p.value.copyWith(mids: [for (final k in p.value.mids) if ((k.t - hit).abs() > 0.005) k]),
          }),
      ],
      props: {for (final p in props.entries) p.key: p.value.copyWith(mids: [for (final k in p.value.mids) if ((k.t - hit).abs() > 0.005) k])},
    );
  }

  /// 別の id で写す(貼り付け・複製)。
  PlusEditObject duplicate(String newId, {int? layer, Duration? start}) => PlusEditObject(
        id: newId,
        kind: kind,
        layer: layer ?? this.layer,
        start: start ?? this.start,
        length: length,
        path: path,
        name: name,
        sourceIn: sourceIn,
        sourceLength: sourceLength,
        opacity: opacity,
        x: x,
        y: y,
        scale: scale,
        volume: volume,
        audioSplit: audioSplit,
        chromaKey: chromaKey,
        brightness: brightness,
        contrast: contrast,
        saturation: saturation,
        speed: speed,
        effects: effects,
        groupLayers: groupLayers,
        points: points,
        props: props,
        sequenceFps: sequenceFps,
        rotation: rotation,
        flipX: flipX,
        flipY: flipY,
        data: data,
        contentSize: contentSize,
      );

  Duration get end => start + length;

  /// [at] でのオブジェクトの中の進み(0〜1)。
  double progressAt(Duration at) => length <= Duration.zero ? 0 : ((at - start).inMicroseconds / length.inMicroseconds).clamp(0.0, 1.0);

  /// フレームごとの効果(変形・画面効果・図形)を持つか。
  bool get hasFrameEffects => effects.any((e) => e.enabled) || kind == PlusEditKind.shape || kind == PlusEditKind.image || isVector || hasAnimatedProps;

  /// 通常の編集のレイヤーのデータで描くもの (D-774)。
  bool get isVector => kind == PlusEditKind.paint || kind == PlusEditKind.text;

  /// 画面に絵として出るもの(動画・図形・絵・ベクター)。
  bool get isVisual => kind == PlusEditKind.video || kind == PlusEditKind.shape || kind == PlusEditKind.image || isVector;

  /// 枠の中で回したり反転したりできるもの (D-773)。
  bool get canRotate => kind == PlusEditKind.image || isVector;

  /// 既定のパラメーターを変化させているか(合成では変えられないので、フレームの道で書き出す、D-744)。
  bool get hasAnimatedProps => props.values.any((p) => p.animated);

  /// 素材を使う長さ(= タイムラインの長さ × 再生速度)。
  Duration get sourceSpan => Duration(microseconds: (length.inMicroseconds * speedIntegral(1)).round());

  /// 再生速度を変化させているか (D-745、ユーザー指定 2026-11-28「動画の再生速度にもトランジション」)。
  bool get speedAnimated => props['speed']?.animated ?? false;

  /// 頭から進み [p](0〜1)までに使う素材の量(オブジェクトの長さに対する倍率)= ∫₀ᵖ 速さ。速さが一定なら 速さ × p。
  double speedIntegral(double p, {Map<String, List<double>> curves = const {}}) {
    final x = p.clamp(0.0, 1.0);
    if (!speedAnimated) return speed * x;
    final n = math.max(8, (x * 256).ceil());
    final h = x / n;
    var sum = 0.0;
    var prev = propAt('speed', 0, curves: curves);
    for (var i = 1; i <= n; i++) {
      final next = propAt('speed', i * h, curves: curves);
      sum += (prev + next) / 2 * h;
      prev = next;
    }
    return sum;
  }

  /// 時刻 [at] での素材の位置(再生速度つき。変化させていれば積み上げた量)。
  Duration sourceTimeAt(Duration at, {Map<String, List<double>> curves = const {}}) =>
      sourceIn + Duration(microseconds: (length.inMicroseconds * speedIntegral(progressAt(at), curves: curves)).round());

  /// 再生速度を変えられるか: 動画と、動画から分離した音声(素材が動画なので書き出し直せる)。
  bool get canChangeSpeed => kind == PlusEditKind.video || (kind == PlusEditKind.audio && linkId != null);

  bool get isTransformed => x != 0 || y != 0 || scale != 1 || props.keys.any(const {'x', 'y', 'scale'}.contains);

  /// 進み [progress] での位置と大きさ(画面の大きさ [size] の中)。変形していなければ画面いっぱい。
  Rect rectAt(Size size, double progress, {Map<String, List<double>> curves = const {}}) {
    if (!isTransformed) return Offset.zero & size;
    final s = propAt('scale', progress, curves: curves);
    return Rect.fromLTWH(propAt('x', progress, curves: curves) * size.width, propAt('y', progress, curves: curves) * size.height, size.width * s, size.height * s);
  }

  PlusEditObject copyWith({
    int? layer,
    Duration? start,
    Duration? length,
    Duration? sourceIn,
    double? opacity,
    double? x,
    double? y,
    double? scale,
    double? volume,
    bool? audioSplit,
    String? linkId,
    Color? chromaKey,
    bool clearChromaKey = false,
    double? brightness,
    double? contrast,
    double? saturation,
    double? speed,
    List<PlusEditEffect>? effects,
    int? groupLayers,
    List<double>? points,
    Map<String, PlusEditParam>? props,
    double? rotation,
  }) =>
      PlusEditObject(
        id: id,
        kind: kind,
        layer: layer ?? this.layer,
        start: start ?? this.start,
        length: length ?? this.length,
        path: path,
        name: name,
        sourceIn: sourceIn ?? this.sourceIn,
        sourceLength: sourceLength,
        opacity: opacity ?? this.opacity,
        x: x ?? this.x,
        y: y ?? this.y,
        scale: scale ?? this.scale,
        volume: volume ?? this.volume,
        audioSplit: audioSplit ?? this.audioSplit,
        linkId: linkId ?? this.linkId,
        chromaKey: clearChromaKey ? null : (chromaKey ?? this.chromaKey),
        brightness: brightness ?? this.brightness,
        contrast: contrast ?? this.contrast,
        saturation: saturation ?? this.saturation,
        speed: speed ?? this.speed,
        effects: effects ?? this.effects,
        groupLayers: groupLayers ?? this.groupLayers,
        points: points ?? this.points,
        props: props ?? this.props,
        sequenceFps: sequenceFps,
        rotation: rotation ?? this.rotation,
        flipX: flipX,
        flipY: flipY,
        data: data,
        contentSize: contentSize,
      );

  PlusEditObject withEffect(PlusEditEffect e) => copyWith(effects: [for (final x in effects) x.id == e.id ? e : x]);
}

@immutable
class PlusEditProject {
  const PlusEditProject({required this.canvas, this.objects = const [], this.blur = 0});

  /// 画面の大きさ(最初の動画の大きさ)。
  final Size canvas;
  final List<PlusEditObject> objects;

  /// シーン全体のぼかし(0 = なし)。
  final double blur;

  /// 全体の長さ(いちばん後ろのオブジェクトの終わり)。
  Duration get duration => objects.fold(Duration.zero, (a, o) => o.end > a ? o.end : a);

  /// 使っているレイヤーの数(画面に出す段の数。少なくとも 4)。
  /// グループ制御の配下のレイヤーまで含める (D-750: 帯の下の灰色の場所が切れないように)。
  int get layerCount => math.max(4, objects.fold(0, (a, o) => math.max(a, o.layer + 1 + (o.kind == PlusEditKind.group ? o.groupLayers : 0))) + 1);

  PlusEditObject? byId(String id) => objects.where((o) => o.id == id).firstOrNull;

  PlusEditProject copyWith({Size? canvas, List<PlusEditObject>? objects, double? blur}) =>
      PlusEditProject(canvas: canvas ?? this.canvas, objects: objects ?? this.objects, blur: blur ?? this.blur);

  PlusEditProject replace(PlusEditObject o) => copyWith(objects: [for (final x in objects) x.id == o.id ? o : x]);

  PlusEditProject remove(String id) {
    final o = byId(id);
    return copyWith(objects: [
      for (final x in objects)
        if (x.id != id)
          // 分離した相手を消したら、動画の音を戻す。
          if (o != null && x.id == o.linkId && x.kind == PlusEditKind.video) x.copyWith(audioSplit: false) else x,
    ]);
  }

  PlusEditProject add(PlusEditObject o) => copyWith(objects: [...objects, o]);

  /// [layer] の [start]〜[start]+[length] が空いているか([except] は除く)。
  bool isFree(int layer, Duration start, Duration length, {String? except}) =>
      !objects.any((o) => o.id != except && o.layer == layer && o.start < start + length && start < o.end);

  /// 動かす(重なるなら動かさない)。時間は 0 より前にしない。
  PlusEditProject move(String id, {required Duration start, required int layer}) {
    final o = byId(id);
    if (o == null) return this;
    final s = start < Duration.zero ? Duration.zero : start;
    final l = math.max(0, layer);
    if (!isFree(l, s, o.length, except: id)) return this;
    return replace(o.copyWith(start: s, layer: l));
  }

  /// [o] に [at] でかかる効果 (D-715): 自分の配下の効果のあとに、そのレイヤーを覆うグループの効果(上のグループから)。
  /// グループはレイヤー L に置くと、L+1〜L+[PlusEditObject.groupLayers] の、置いた時間のオブジェクトにかかる。
  List<(PlusEditEffect, PlusEditObject)> effectsFor(PlusEditObject o, Duration at) {
    final groups = [
      for (final g in objects)
        if (g.kind == PlusEditKind.group && g.layer < o.layer && o.layer <= g.layer + g.groupLayers && g.start <= at && at < g.end) g,
    ]..sort((a, b) => b.layer.compareTo(a.layer));
    return [
      for (final e in o.effects)
        if (e.enabled) (e, o),
      for (final g in groups)
        for (final e in g.effects)
          if (e.enabled) (e, g),
    ];
  }

  /// フレームの道で書き出す要るか (D-717): 効果・図形・グループの効果があるとき。
  bool get needsFrameRender => objects.any((o) => o.hasFrameEffects);

  /// 右の端のハンドル (D-714): 長さを [delta] だけ変える。素材の残り・次のオブジェクト・0.1 秒より短くはしない。
  PlusEditProject trimEnd(String id, Duration delta) {
    final o = byId(id);
    if (o == null) return this;
    var len = o.length + delta;
    const minLen = Duration(milliseconds: 100);
    if (len < minLen) len = minLen;
    if (o.sourceLength != null) {
      final maxLen = Duration(microseconds: ((o.sourceLength! - o.sourceIn).inMicroseconds / o.speed).floor());
      if (len > maxLen) len = maxLen;
    }
    if (!isFree(o.layer, o.start, len, except: id)) return this;
    return replace(o.copyWith(length: len));
  }

  /// 左の端のハンドル (D-714): 始まりを [delta] だけ動かし、終わりはそのまま(素材の開始も同じだけずらす)。
  PlusEditProject trimStart(String id, Duration delta) {
    final o = byId(id);
    if (o == null) return this;
    var d = delta;
    const minLen = Duration(milliseconds: 100);
    if (o.length - d < minLen) d = o.length - minLen;
    if (o.start + d < Duration.zero) d = -o.start;
    if (o.kind != PlusEditKind.filter) {
      final inDelta = Duration(microseconds: (d.inMicroseconds * o.speed).round());
      if (o.sourceIn + inDelta < Duration.zero) d = Duration(microseconds: (-o.sourceIn.inMicroseconds / o.speed).round());
    }
    final next = o.copyWith(start: o.start + d, length: o.length - d, sourceIn: o.kind == PlusEditKind.filter ? o.sourceIn : o.sourceIn + Duration(microseconds: (d.inMicroseconds * o.speed).round()));
    if (!isFree(next.layer, next.start, next.length, except: id)) return this;
    return replace(next);
  }

  /// 再生速度を変える (D-714): タイムラインの長さはそのまま(素材を使う長さが変わる)、素材の残りに収まらなければ短くする。
  PlusEditProject setSpeed(String id, double speed) {
    final o = byId(id);
    if (o == null || !o.canChangeSpeed) return this;
    final sp = speed.clamp(0.25, 4.0).toDouble();
    var len = o.length;
    if (o.sourceLength != null) {
      final maxLen = Duration(microseconds: ((o.sourceLength! - o.sourceIn).inMicroseconds / sp).floor());
      if (len > maxLen) len = maxLen;
    }
    return replace(o.copyWith(speed: sp, length: len));
  }

  /// 書き出しの前に、再生速度を変えたオブジェクトの素材をその速さで書き出し直す仕事 (D-714)。
  /// キー = 素材と範囲と速さ(分離した動画と音声は同じ 1 本を使う)。
  Map<String, pve.VideoRenderData> speedJobs({required String idPrefix}) {
    final jobs = <String, pve.VideoRenderData>{};
    for (final o in objects) {
      // 速さを変化させているもの (D-745) は書き出し直さない(フレームの道で、素材の位置を積み上げて取る)。
      if (o.speed == 1 || o.path == null || !o.canChangeSpeed || o.speedAnimated) continue;
      final key = speedKey(o);
      jobs.putIfAbsent(
          key,
          () => pve.VideoRenderData(
                id: '$idPrefix-${jobs.length}',
                videoSegments: [pve.VideoSegment(video: pve.EditorVideo.file(o.path!), startTime: o.sourceIn, endTime: o.sourceIn + o.sourceSpan, playbackSpeed: o.speed)],
                outputFormat: pve.VideoOutputFormat.mp4,
              ));
    }
    return jobs;
  }

  static String speedKey(PlusEditObject o) => '${o.path}|${o.sourceIn.inMicroseconds}|${o.sourceSpan.inMicroseconds}|${o.speed}';

  /// 動画の音声を分離する: 動画は無音、同じ時間の音声オブジェクトを、下(番号の小さい側でなく、空いている次のレイヤー)に。
  PlusEditProject splitAudio(String id, {required String newId}) {
    final v = byId(id);
    if (v == null || v.kind != PlusEditKind.video || v.audioSplit) return this;
    var layer = v.layer + 1;
    while (!isFree(layer, v.start, v.length)) {
      layer++;
    }
    final a = PlusEditObject(
      id: newId,
      kind: PlusEditKind.audio,
      layer: layer,
      start: v.start,
      length: v.length,
      path: v.path,
      name: v.name,
      sourceIn: v.sourceIn,
      sourceLength: v.sourceLength,
      volume: v.volume,
      linkId: v.id,
      speed: v.speed,
    );
    return replace(v.copyWith(audioSplit: true, linkId: newId)).add(a);
  }

  /// 書き出しの指示。動画が 1 つも無ければ null(合成は動画のレイヤーが要る)。
  /// [speedRendered] = [speedJobs] で書き出し直した素材(キー → ファイル)。あるオブジェクトは、その素材の頭から使う。
  pve.VideoRenderData? toRenderData({required String id, int? bitrate, Map<String, String> speedRendered = const {}}) {
    String pathOf(PlusEditObject o) => speedRendered[speedKey(o)] ?? o.path!;
    Duration inOf(PlusEditObject o) => speedRendered.containsKey(speedKey(o)) ? Duration.zero : o.sourceIn;
    final videos = [for (final o in objects) if (o.kind == PlusEditKind.video && o.path != null) o]
      ..sort((a, b) => a.layer != b.layer ? a.layer.compareTo(b.layer) : a.start.compareTo(b.start));
    if (videos.isEmpty) return null;
    final w = canvas.width, h = canvas.height;
    return pve.VideoRenderData(
      id: id,
      composition: pve.VideoComposition(
        canvasSize: canvas,
        layers: [
          for (final v in videos)
            pve.VideoLayer(
              opacity: v.opacity.clamp(0, 1).toDouble(),
              clips: [
                pve.VideoSegment(
                  video: pve.EditorVideo.file(pathOf(v)),
                  startTime: inOf(v),
                  endTime: inOf(v) + v.length,
                  timelineStart: v.start,
                  volume: v.audioSplit ? 0 : v.volume,
                  transform: v.isTransformed ? pve.SegmentTransform(offset: Offset(v.x * w, v.y * h), size: Size(w * v.scale, h * v.scale), fit: pve.SegmentFit.contain) : null,
                  chromaKey: v.chromaKey == null ? null : pve.ChromaKey(color: v.chromaKey!),
                ),
              ],
            ),
        ],
      ),
      audioTracks: [
        for (final a in objects)
          if (a.kind == PlusEditKind.audio && a.path != null)
            pve.VideoAudioTrack(path: pathOf(a), volume: a.volume, audioStartTime: inOf(a), audioEndTime: inOf(a) + a.length, startTime: a.start, endTime: a.end),
      ],
      colorFilters: [
        for (final f in objects)
          if (f.kind == PlusEditKind.filter && f.length > Duration.zero) pve.ColorFilter(matrix: plusEditColorMatrix(brightness: f.brightness, contrast: f.contrast, saturation: f.saturation), startTime: f.start, endTime: f.end),
      ],
      blur: blur > 0 ? blur : null,
      endTime: duration,
      bitrate: bitrate,
      outputFormat: pve.VideoOutputFormat.mp4,
    );
  }
}

/// 色の補正の行列(4×5、Flutter の ColorFilter.matrix と同じ形)。彩度 → コントラスト → 明るさの順にかける。
List<double> plusEditColorMatrix({double brightness = 0, double contrast = 0, double saturation = 0}) {
  const lr = 0.2126, lg = 0.7152, lb = 0.0722;
  final s = (1 + saturation).clamp(0.0, 3.0);
  final sat = <double>[
    lr * (1 - s) + s, lg * (1 - s), lb * (1 - s), 0, 0,
    lr * (1 - s), lg * (1 - s) + s, lb * (1 - s), 0, 0,
    lr * (1 - s), lg * (1 - s), lb * (1 - s) + s, 0, 0,
    0, 0, 0, 1, 0,
  ];
  final c = (1 + contrast).clamp(0.0, 3.0);
  final t = 128 * (1 - c) + brightness * 255;
  return [
    for (var r = 0; r < 4; r++)
      for (var col = 0; col < 5; col++)
        r == 3
            ? sat[r * 5 + col]
            : sat[r * 5 + col] * c + (col == 4 ? t : 0),
  ];
}

/// 通常の編集へ戻すときの分け方 (D-770、ユーザー指定 2026-11-29「PlusEdit から通常画面に戻る、透明な動画形式に焼き込む」):
/// - [base] = 通常の編集でそのまま扱う動画: フレームの効果の無い動画(グループの効果も掛かっていない)・音声・フィルタとぼかし。
///   フレームの道に回した動画の音も、ここに音声として残す。動画が 1 つも残らなければ null(全部を 1 本に焼き込む)。
/// - [overlay] = 透明なコマに焼き込むもの: 図形・絵・グループ・効果の掛かった動画(いつも動画の上に重なる)。
({PlusEditProject? base, PlusEditProject overlay}) plusEditSplitForEditor(PlusEditProject p) {
  bool grouped(PlusEditObject o) => p.objects.any((g) =>
      g.kind == PlusEditKind.group && g.effects.any((e) => e.enabled) && g.layer < o.layer && o.layer <= g.layer + g.groupLayers && g.start < o.end && o.start < g.end);
  final base = <PlusEditObject>[];
  final overlay = <PlusEditObject>[];
  for (final o in p.objects) {
    switch (o.kind) {
      case PlusEditKind.audio || PlusEditKind.filter:
        base.add(o);
      case PlusEditKind.video when !o.hasFrameEffects && !grouped(o):
        base.add(o);
      case PlusEditKind.video:
        overlay.add(o.copyWith(audioSplit: true));
        if (!o.audioSplit && o.volume > 0 && o.path != null) {
          base.add(PlusEditObject(id: '${o.id}-audio', kind: PlusEditKind.audio, layer: o.layer, start: o.start, length: o.length, path: o.path, name: o.name, sourceIn: o.sourceIn, sourceLength: o.sourceLength, volume: o.volume, speed: o.speed));
        }
      case PlusEditKind.shape || PlusEditKind.image || PlusEditKind.group || PlusEditKind.paint || PlusEditKind.text:
        overlay.add(o);
    }
  }
  return (
    base: base.any((o) => o.kind == PlusEditKind.video) ? p.copyWith(objects: base) : null,
    overlay: p.copyWith(objects: overlay, blur: 0),
  );
}

/// [base] が、元の動画を手を加えずにそのまま 1 つ置いただけか (D-770: そのときは書き出し直さず、元のものを返す)。
bool plusEditIsUntouchedOriginal(PlusEditProject base, String originalPath) {
  if (base.blur > 0 || base.objects.length != 1) return false;
  final o = base.objects.single;
  return o.kind == PlusEditKind.video &&
      o.path == originalPath &&
      o.start == Duration.zero &&
      o.sourceIn == Duration.zero &&
      o.speed == 1 &&
      !o.isTransformed &&
      !o.audioSplit &&
      o.volume == 1 &&
      o.props.isEmpty &&
      o.chromaKey == null &&
      (o.sourceLength == null || (o.sourceLength! - o.length).inMilliseconds.abs() <= 50);
}
