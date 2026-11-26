import 'dart:math' as math;
import 'dart:ui' show Color, Offset, Size;

import 'package:flutter/foundation.dart';
import 'package:pro_video_editor/pro_video_editor.dart' as pve;

import 'exedit_effects.dart';

/// **ExEdit モード** (D-713、ユーザー指定 2026-11-26「オブジェクト毎(動画オブジェクトは音声と動画本体に分離)にレイヤー分けして、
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
enum ExEditKind { video, audio, filter, shape, group }

/// 効果のパラメーター (D-715): 始めと終わりの値と、変化のしかた(カーブ)。[animated] でなければ [start] だけ。
@immutable
class ExEditParam {
  const ExEditParam(this.start, {double? end, this.curve = 'linear', this.animated = false}) : end = end ?? start;
  final double start;
  final double end;
  final String curve;
  final bool animated;

  /// オブジェクトの中での進み [progress](0〜1)での値。
  double valueAt(double progress, {Map<String, List<double>> curves = const {}}) =>
      !animated ? start : start + (end - start) * exEditCurve(curve, progress, tables: curves);

  ExEditParam copyWith({double? start, double? end, String? curve, bool? animated}) =>
      ExEditParam(start ?? this.start, end: end ?? this.end, curve: curve ?? this.curve, animated: animated ?? this.animated);
}

/// オブジェクトの配下の効果 1 つ (D-715、AviUtl の「フィルタ効果」)。[spec] = 組み込み(`rotate3d` など)かプラグイン(`plugin:…`)。
@immutable
class ExEditEffect {
  const ExEditEffect({required this.id, required this.spec, this.enabled = true, this.params = const {}});
  final String id;
  final String spec;
  final bool enabled;
  final Map<String, ExEditParam> params;

  ExEditEffect copyWith({bool? enabled, Map<String, ExEditParam>? params}) => ExEditEffect(id: id, spec: spec, enabled: enabled ?? this.enabled, params: params ?? this.params);

  ExEditEffect withParam(String name, ExEditParam p) => copyWith(params: {...params, name: p});

  /// [specOf] の宣言の既定値で埋めて、進み [progress] での値。
  Map<String, double> valuesAt(double progress, ExEditEffectSpec? spec, {Map<String, List<double>> curves = const {}}) => {
        for (final ps in spec?.params ?? const <ExEditParamSpec>[]) ps.name: ps.value,
        for (final e in params.entries) e.key: e.value.valueAt(progress, curves: curves),
      };
}

@immutable
class ExEditObject {
  const ExEditObject({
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
  });

  final String id;
  final ExEditKind kind;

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
  /// 書き出しでは、合成の前にこの速さで書き出し直した素材を使う([ExEditProject.speedJobs])。
  final double speed;

  /// 配下の効果(上から順にかける、D-715)。
  final List<ExEditEffect> effects;

  /// グループ: 下の何レイヤーにかけるか(1〜)。
  final int groupLayers;

  Duration get end => start + length;

  /// [at] でのオブジェクトの中の進み(0〜1)。
  double progressAt(Duration at) => length <= Duration.zero ? 0 : ((at - start).inMicroseconds / length.inMicroseconds).clamp(0.0, 1.0);

  /// フレームごとの効果(変形・画面効果・図形)を持つか。
  bool get hasFrameEffects => effects.any((e) => e.enabled) || kind == ExEditKind.shape;

  /// 素材を使う長さ(= タイムラインの長さ × 再生速度)。
  Duration get sourceSpan => Duration(microseconds: (length.inMicroseconds * speed).round());

  /// 再生速度を変えられるか: 動画と、動画から分離した音声(素材が動画なので書き出し直せる)。
  bool get canChangeSpeed => kind == ExEditKind.video || (kind == ExEditKind.audio && linkId != null);

  bool get isTransformed => x != 0 || y != 0 || scale != 1;

  ExEditObject copyWith({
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
    List<ExEditEffect>? effects,
    int? groupLayers,
  }) =>
      ExEditObject(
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
      );

  ExEditObject withEffect(ExEditEffect e) => copyWith(effects: [for (final x in effects) x.id == e.id ? e : x]);
}

@immutable
class ExEditProject {
  const ExEditProject({required this.canvas, this.objects = const [], this.blur = 0});

  /// 画面の大きさ(最初の動画の大きさ)。
  final Size canvas;
  final List<ExEditObject> objects;

  /// シーン全体のぼかし(0 = なし)。
  final double blur;

  /// 全体の長さ(いちばん後ろのオブジェクトの終わり)。
  Duration get duration => objects.fold(Duration.zero, (a, o) => o.end > a ? o.end : a);

  /// 使っているレイヤーの数(画面に出す段の数。少なくとも 4)。
  int get layerCount => math.max(4, objects.fold(0, (a, o) => math.max(a, o.layer + 1)) + 1);

  ExEditObject? byId(String id) => objects.where((o) => o.id == id).firstOrNull;

  ExEditProject copyWith({Size? canvas, List<ExEditObject>? objects, double? blur}) =>
      ExEditProject(canvas: canvas ?? this.canvas, objects: objects ?? this.objects, blur: blur ?? this.blur);

  ExEditProject replace(ExEditObject o) => copyWith(objects: [for (final x in objects) x.id == o.id ? o : x]);

  ExEditProject remove(String id) {
    final o = byId(id);
    return copyWith(objects: [
      for (final x in objects)
        if (x.id != id)
          // 分離した相手を消したら、動画の音を戻す。
          if (o != null && x.id == o.linkId && x.kind == ExEditKind.video) x.copyWith(audioSplit: false) else x,
    ]);
  }

  ExEditProject add(ExEditObject o) => copyWith(objects: [...objects, o]);

  /// [layer] の [start]〜[start]+[length] が空いているか([except] は除く)。
  bool isFree(int layer, Duration start, Duration length, {String? except}) =>
      !objects.any((o) => o.id != except && o.layer == layer && o.start < start + length && start < o.end);

  /// 動かす(重なるなら動かさない)。時間は 0 より前にしない。
  ExEditProject move(String id, {required Duration start, required int layer}) {
    final o = byId(id);
    if (o == null) return this;
    final s = start < Duration.zero ? Duration.zero : start;
    final l = math.max(0, layer);
    if (!isFree(l, s, o.length, except: id)) return this;
    return replace(o.copyWith(start: s, layer: l));
  }

  /// [o] に [at] でかかる効果 (D-715): 自分の配下の効果のあとに、そのレイヤーを覆うグループの効果(上のグループから)。
  /// グループはレイヤー L に置くと、L+1〜L+[ExEditObject.groupLayers] の、置いた時間のオブジェクトにかかる。
  List<(ExEditEffect, ExEditObject)> effectsFor(ExEditObject o, Duration at) {
    final groups = [
      for (final g in objects)
        if (g.kind == ExEditKind.group && g.layer < o.layer && o.layer <= g.layer + g.groupLayers && g.start <= at && at < g.end) g,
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
  ExEditProject trimEnd(String id, Duration delta) {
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
  ExEditProject trimStart(String id, Duration delta) {
    final o = byId(id);
    if (o == null) return this;
    var d = delta;
    const minLen = Duration(milliseconds: 100);
    if (o.length - d < minLen) d = o.length - minLen;
    if (o.start + d < Duration.zero) d = -o.start;
    if (o.kind != ExEditKind.filter) {
      final inDelta = Duration(microseconds: (d.inMicroseconds * o.speed).round());
      if (o.sourceIn + inDelta < Duration.zero) d = Duration(microseconds: (-o.sourceIn.inMicroseconds / o.speed).round());
    }
    final next = o.copyWith(start: o.start + d, length: o.length - d, sourceIn: o.kind == ExEditKind.filter ? o.sourceIn : o.sourceIn + Duration(microseconds: (d.inMicroseconds * o.speed).round()));
    if (!isFree(next.layer, next.start, next.length, except: id)) return this;
    return replace(next);
  }

  /// 再生速度を変える (D-714): タイムラインの長さはそのまま(素材を使う長さが変わる)、素材の残りに収まらなければ短くする。
  ExEditProject setSpeed(String id, double speed) {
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
      if (o.speed == 1 || o.path == null || !o.canChangeSpeed) continue;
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

  static String speedKey(ExEditObject o) => '${o.path}|${o.sourceIn.inMicroseconds}|${o.sourceSpan.inMicroseconds}|${o.speed}';

  /// 動画の音声を分離する: 動画は無音、同じ時間の音声オブジェクトを、下(番号の小さい側でなく、空いている次のレイヤー)に。
  ExEditProject splitAudio(String id, {required String newId}) {
    final v = byId(id);
    if (v == null || v.kind != ExEditKind.video || v.audioSplit) return this;
    var layer = v.layer + 1;
    while (!isFree(layer, v.start, v.length)) {
      layer++;
    }
    final a = ExEditObject(
      id: newId,
      kind: ExEditKind.audio,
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
    String pathOf(ExEditObject o) => speedRendered[speedKey(o)] ?? o.path!;
    Duration inOf(ExEditObject o) => speedRendered.containsKey(speedKey(o)) ? Duration.zero : o.sourceIn;
    final videos = [for (final o in objects) if (o.kind == ExEditKind.video && o.path != null) o]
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
          if (a.kind == ExEditKind.audio && a.path != null)
            pve.VideoAudioTrack(path: pathOf(a), volume: a.volume, audioStartTime: inOf(a), audioEndTime: inOf(a) + a.length, startTime: a.start, endTime: a.end),
      ],
      colorFilters: [
        for (final f in objects)
          if (f.kind == ExEditKind.filter && f.length > Duration.zero) pve.ColorFilter(matrix: exEditColorMatrix(brightness: f.brightness, contrast: f.contrast, saturation: f.saturation), startTime: f.start, endTime: f.end),
      ],
      blur: blur > 0 ? blur : null,
      endTime: duration,
      bitrate: bitrate,
      outputFormat: pve.VideoOutputFormat.mp4,
    );
  }
}

/// 色の補正の行列(4×5、Flutter の ColorFilter.matrix と同じ形)。彩度 → コントラスト → 明るさの順にかける。
List<double> exEditColorMatrix({double brightness = 0, double contrast = 0, double saturation = 0}) {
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
