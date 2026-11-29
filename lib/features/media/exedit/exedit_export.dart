import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Size;
import 'package:pro_video_editor/pro_video_editor.dart' as pve;

import 'exedit_model.dart';
import 'exedit_render.dart';

/// フレームの道の書き出し (D-717、ユーザー決定 2026-11-27「1080p・60fps・5 分」)。
///
/// 効果(変形・画面効果・図形・グループ)があると、合成だけでは書き出せない。そのときは:
/// 1. [chunkSeconds] 秒ずつ、動画のオブジェクトの素材からその時刻のフレームを取る(再生速度もここで効く)。
/// 2. 1 フレームずつ Canvas で重ねる([renderExEditFrame])→ PNG を一時ファイルに。
/// 3. その塊を連番の書き出しで mp4 にし、フレームのファイルはすぐ消す(1080p・60fps・5 分を全部置くとディスクに入らない)。
/// 4. 最後に塊をつなぎ、音声(音声のオブジェクトと、分離していない動画の音)を重ねる。
const exEditMaxSize = Size(1920, 1080);
const exEditMaxFps = 60;
const exEditMaxDuration = Duration(minutes: 5);
const exEditChunkSeconds = 2;

/// 書き出しの大きさ: 画面の大きさを、縦横比を保って 1080p に収める(偶数に丸める)。
Size exEditOutputSize(Size canvas) {
  final longSide = math.max(canvas.width, canvas.height);
  final shortSide = math.min(canvas.width, canvas.height);
  final k = math.min(1.0, math.min(exEditMaxSize.width / longSide, exEditMaxSize.height / shortSide));
  int even(double v) => math.max(2, (v * k / 2).round() * 2);
  return Size(even(canvas.width).toDouble(), even(canvas.height).toDouble());
}

/// 書き出せない理由(長すぎる)。無ければ null。
String? exEditLimitError(ExEditProject p) => p.duration > exEditMaxDuration ? 'too-long' : null;

/// フレームの時刻(0 からの [fps] ごと、[from] 以上 [to] 未満)。
List<Duration> exEditFrameTimes(Duration from, Duration to, int fps) {
  final step = 1000000 / fps;
  final first = (from.inMicroseconds / step).ceil();
  final last = (to.inMicroseconds / step).ceil();
  return [for (var i = first; i < last; i++) Duration(microseconds: (i * step).round())];
}

/// 動画のオブジェクト [o] の、時刻 [at] での素材の位置(再生速度つき)。
Duration exEditSourceTime(ExEditObject o, Duration at, {Map<String, List<double>> curves = const {}}) => o.sourceTimeAt(at, curves: curves);

/// 塊ごとに要る素材のフレーム: オブジェクトの id → (塊の中のフレームの番号, 素材の時刻)。
Map<String, List<(int, Duration)>> exEditFramePlan(ExEditProject p, List<Duration> times, {Map<String, List<double>> curves = const {}}) {
  final out = <String, List<(int, Duration)>>{};
  for (final o in p.objects) {
    if (o.kind != ExEditKind.video || o.path == null) continue;
    for (var i = 0; i < times.length; i++) {
      final t = times[i];
      if (o.start <= t && t < o.end) out.putIfAbsent(o.id, () => []).add((i, exEditClampSource(o, exEditSourceTime(o, t, curves: curves))));
    }
  }
  return out;
}

/// 素材の時刻を素材の中に収める (D-754): 素材の長さ(入れ物の長さ)は映像より少し長いことがあり、端ちょうどの
/// フレームは取れない(iOS は時刻の誤差 0 で取る)。終わりの [exEditSourceTailGuard] 手前までにする。
const exEditSourceTailGuard = Duration(milliseconds: 50);

Duration exEditClampSource(ExEditObject o, Duration t) {
  if (t < Duration.zero) return Duration.zero;
  final len = o.sourceLength;
  if (len == null || len <= exEditSourceTailGuard) return t;
  final last = len - exEditSourceTailGuard;
  return t > last ? last : t;
}

/// 取れなかったフレームを埋める (D-754、ユーザー指摘 2026-11-29「動画オブジェクトのせいで書き出せない」)。
/// 素材のフレーム取りは、取れなかった時刻を空のデータで返す(iOS / Android とも)。そのまま画像として読むと書き出し
/// ごと失敗するので: 同じ塊の直前のフレーム → 直後のフレーム → 前の塊の最後のフレーム([carry])の順に借りる。
/// どれも無ければ null(そのフレームではそのオブジェクトを描かない)。
List<Uint8List?> exEditFillMissingFrames(List<Uint8List> shots, {Uint8List? carry}) {
  final out = <Uint8List?>[for (final b in shots) b.isEmpty ? null : b];
  Uint8List? prev = carry;
  final firstGood = out.firstWhere((b) => b != null, orElse: () => null);
  for (var i = 0; i < out.length; i++) {
    if (out[i] != null) {
      prev = out[i];
    } else {
      out[i] = prev ?? firstGood;
    }
  }
  return out;
}

/// 音声: 音声のオブジェクトと、音声を分離していない動画の音(素材から、その時間だけ)。再生速度はフレームの道では
/// 音に効かない(速さを変えた素材の音は [ExEditProject.speedJobs] と同じく書き出し直したものを使う)。
List<pve.VideoAudioTrack> exEditAudioTracks(ExEditProject p, {Map<String, String> speedRendered = const {}}) => [
      for (final o in p.objects)
        // 速さを変化させているもの (D-745) の音は出さない(音の合成は速さを途中で変えられない)。
        if (o.path != null && ((o.kind == ExEditKind.audio) || (o.kind == ExEditKind.video && !o.audioSplit)) && o.volume > 0 && !o.speedAnimated)
          () {
            final key = ExEditProject.speedKey(o);
            final rendered = speedRendered[key];
            final from = rendered != null ? Duration.zero : o.sourceIn;
            return pve.VideoAudioTrack(path: rendered ?? o.path!, volume: o.volume, audioStartTime: from, audioEndTime: from + o.length, startTime: o.start, endTime: o.end);
          }(),
    ];

/// フレームの道で書き出す。[fps] は 60 まで。返すのは書き出したファイル。
Future<File> exportExEditFrames({
  required ExEditProject project,
  required Directory workDir,
  required ExEditSpecOf specOf,
  int fps = 30,
  ExEditShaders? shaders,
  ExEditPluginHooks? hooks,
  Map<String, List<double>> curves = const {},
  Map<String, String> speedRendered = const {},
  void Function(double progress)? onProgress,
  bool Function()? cancelled,
}) async {
  if (exEditLimitError(project) != null) throw StateError('ExEdit: longer than ${exEditMaxDuration.inMinutes} minutes');
  final rate = fps.clamp(1, exEditMaxFps);
  final out = exEditOutputSize(project.canvas);
  final total = project.duration;
  final stamp = DateTime.now().microsecondsSinceEpoch;
  final dir = Directory('${workDir.path}/exedit-$stamp')..createSync(recursive: true);
  final chunks = <String>[];
  // オブジェクトごとの、最後に取れた素材のフレーム(次の塊の頭が取れなかったときに借りる、D-754)。
  final lastShot = <String, Uint8List>{};
  try {
    for (var from = Duration.zero; from < total; from += const Duration(seconds: exEditChunkSeconds)) {
      // 止めたら (D-747) 次の塊から先は作らない。
      if (cancelled?.call() ?? false) throw StateError('ExEdit: export cancelled');
      final to = from + const Duration(seconds: exEditChunkSeconds) < total ? from + const Duration(seconds: exEditChunkSeconds) : total;
      final times = exEditFrameTimes(from, to, rate);
      if (times.isEmpty) continue;
      // 素材のフレームを取る(オブジェクトごとにまとめて)。
      final plan = exEditFramePlan(project, times, curves: curves);
      final frames = List.generate(times.length, (_) => <String, ui.Image>{});
      for (final e in plan.entries) {
        final o = project.byId(e.key)!;
        final shots = await pve.ProVideoEditor.instance.getThumbnails(pve.ThumbnailConfigs(
          video: pve.EditorVideo.file(o.path!),
          outputSize: out,
          boxFit: pve.ThumbnailBoxFit.contain,
          timestamps: [for (final (_, t) in e.value) t],
          outputFormat: pve.ThumbnailFormat.jpeg,
        ));
        final filled = exEditFillMissingFrames(shots, carry: lastShot[o.id]);
        for (var k = 0; k < filled.length && k < e.value.length; k++) {
          final bytes = filled[k];
          if (bytes == null) continue;
          try {
            final codec = await ui.instantiateImageCodec(bytes);
            frames[e.value[k].$1][o.id] = (await codec.getNextFrame()).image;
            codec.dispose();
            lastShot[o.id] = bytes;
          } catch (err) {
            debugPrint('exedit: frame ${o.id}@${e.value[k].$2.inMilliseconds}ms $err');
          }
        }
      }
      // 1 フレームずつ描いて PNG に。
      final files = <pve.StopMotionFrame>[];
      final paths = <String>[];
      for (var i = 0; i < times.length; i++) {
        final img = await renderExEditFrame(project: project, at: times[i], out: out, frames: frames[i], specOf: specOf, shaders: shaders, hooks: hooks, curves: curves);
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        img.dispose();
        for (final f in frames[i].values) {
          f.dispose();
        }
        final file = File('${dir.path}/f${chunks.length}-$i.png');
        await file.writeAsBytes(png!.buffer.asUint8List(), flush: true);
        files.add(pve.StopMotionFrame(image: pve.EditorLayerImage.file(file.path)));
        paths.add(file.path);
        onProgress?.call((times[i].inMicroseconds / total.inMicroseconds).clamp(0.0, 1.0) * 0.9);
      }
      final chunk = '${dir.path}/chunk${chunks.length}.mp4';
      await pve.ProVideoEditor.instance.renderStopMotionToFile(chunk, pve.StopMotionRenderData(id: 'exedit-$stamp-${chunks.length}', frames: files, frameRate: rate.toDouble(), resolution: out));
      for (final path in paths) {
        try {
          File(path).deleteSync();
        } catch (_) {}
      }
      chunks.add(chunk);
    }
    if (chunks.isEmpty) throw StateError('ExEdit: nothing to export');
    final result = File('${workDir.path}/exedit-$stamp.mp4');
    await pve.ProVideoEditor.instance.renderVideoToFile(
      result.path,
      pve.VideoRenderData(
        id: 'exedit-$stamp-join',
        videoSegments: [for (final c in chunks) pve.VideoSegment(video: pve.EditorVideo.file(c))],
        audioTracks: exEditAudioTracks(project, speedRendered: speedRendered),
        outputFormat: pve.VideoOutputFormat.mp4,
      ),
    );
    onProgress?.call(1);
    return result;
  } finally {
    try {
      dir.deleteSync(recursive: true);
    } catch (e) {
      debugPrint('exedit: cleanup $e');
    }
  }
}
