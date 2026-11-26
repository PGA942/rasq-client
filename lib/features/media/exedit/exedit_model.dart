import 'dart:math' as math;
import 'dart:ui' show Color, Offset, Size;

import 'package:flutter/foundation.dart';
import 'package:pro_video_editor/pro_video_editor.dart' as pve;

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

enum ExEditKind { video, audio, filter }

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

  Duration get end => start + length;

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
      );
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
    );
    return replace(v.copyWith(audioSplit: true, linkId: newId)).add(a);
  }

  /// 書き出しの指示。動画が 1 つも無ければ null(合成は動画のレイヤーが要る)。
  pve.VideoRenderData? toRenderData({required String id, int? bitrate}) {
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
                  video: pve.EditorVideo.file(v.path!),
                  startTime: v.sourceIn,
                  endTime: v.sourceIn + v.length,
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
            pve.VideoAudioTrack(path: a.path!, volume: a.volume, audioStartTime: a.sourceIn, audioEndTime: a.sourceIn + a.length, startTime: a.start, endTime: a.end),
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
