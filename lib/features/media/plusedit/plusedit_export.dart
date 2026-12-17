import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Size;
import 'package:pro_video_editor/pro_video_editor.dart' as pve;

import '../direct_encode.dart';
import '../foreground_retry.dart';
import 'plusedit_audio.dart' show PlusEditAudioMeters;
import 'plusedit_model.dart';
import 'plusedit_render.dart';

/// フレームの道の書き出し (D-717、ユーザー決定 2026-11-27「1080p・60fps・5 分」)。
///
/// 効果(変形・画面効果・図形・グループ)があると、合成だけでは書き出せない。そのときは:
/// 1. [chunkSeconds] 秒ずつ、動画のオブジェクトの素材からその時刻のフレームを取る(再生速度もここで効く)。
/// 2. 1 フレームずつ Canvas で重ねる([renderPlusEditFrame])→ PNG を一時ファイルに。
/// 3. その塊を連番の書き出しで mp4 にし、フレームのファイルはすぐ消す(1080p・60fps・5 分を全部置くとディスクに入らない)。
/// 4. 最後に塊をつなぎ、音声(音声のオブジェクトと、分離していない動画の音)を重ねる。
const plusEditMaxSize = Size(1920, 1080);
const plusEditMaxFps = 60;
const plusEditMaxDuration = Duration(minutes: 5);
const plusEditChunkSeconds = 2;

/// 素材のフレームを一度に頼む数 (D-765)。
const plusEditThumbBatch = 10;

/// 素材のフレームを頼んで返ってこないとき、待つ長さ (D-769)。過ぎたら、その分は取れなかったものとして先へ進む。
const plusEditThumbTimeout = Duration(seconds: 12);

/// 頼み直しで待つ長さ (D-769)。
const plusEditThumbRetryTimeout = Duration(seconds: 12);

/// フレームを取る前に素材を揃えるときの指示 (D-769、iPad で書き出しが 3% で止まった件): 使う範囲だけを、音無しの H.264 の
/// 1080p(8Mbps → `AVAssetExportPreset1920x1080`)に書き出し直す。iPad の動画(HEVC など)は時刻ちょうどのフレームを
/// 取る呼び出しが途中で返ってこなくなった(記録: 10 枚 → 10 枚 → 3 回目で止まる)。
pve.VideoRenderData plusEditNormalizeJob(PlusEditObject o, {required String id}) => pve.VideoRenderData(
      id: id,
      videoSegments: [pve.VideoSegment(video: pve.EditorVideo.file(o.path!), startTime: o.sourceIn, endTime: o.sourceIn + o.sourceSpan)],
      enableAudio: false,
      bitrate: 8000000,
      outputFormat: pve.VideoOutputFormat.mp4,
    );

/// 素材の時刻を、揃えた素材の中の時刻に([plusEditNormalizeJob] は [PlusEditObject.sourceIn] から使う範囲だけ)。
Duration plusEditNormalizedTime(PlusEditObject o, Duration source) {
  final t = source - o.sourceIn;
  final span = o.sourceSpan;
  final last = span > plusEditSourceTailGuard ? span - plusEditSourceTailGuard : Duration.zero;
  if (t < Duration.zero) return Duration.zero;
  return t > last ? last : t;
}

/// 書き出しの大きさ: 画面の大きさを、縦横比を保って 1080p に収める(偶数に丸める)。
Size plusEditOutputSize(Size canvas) {
  final longSide = math.max(canvas.width, canvas.height);
  final shortSide = math.min(canvas.width, canvas.height);
  final k = math.min(1.0, math.min(plusEditMaxSize.width / longSide, plusEditMaxSize.height / shortSide));
  int even(double v) => math.max(2, (v * k / 2).round() * 2);
  return Size(even(canvas.width).toDouble(), even(canvas.height).toDouble());
}

/// 書き出せない理由(長すぎる)。無ければ null。
String? plusEditLimitError(PlusEditProject p) => p.duration > plusEditMaxDuration ? 'too-long' : null;

/// フレームの時刻(0 からの [fps] ごと、[from] 以上 [to] 未満)。
List<Duration> plusEditFrameTimes(Duration from, Duration to, int fps) {
  final step = 1000000 / fps;
  final first = (from.inMicroseconds / step).ceil();
  final last = (to.inMicroseconds / step).ceil();
  return [for (var i = first; i < last; i++) Duration(microseconds: (i * step).round())];
}

/// 動画のオブジェクト [o] の、時刻 [at] での素材の位置(再生速度つき)。
Duration plusEditSourceTime(PlusEditObject o, Duration at, {Map<String, List<double>> curves = const {}}) => o.sourceTimeAt(at, curves: curves);

/// 塊ごとに要る素材のフレーム: オブジェクトの id → (塊の中のフレームの番号, 素材の時刻)。
Map<String, List<(int, Duration)>> plusEditFramePlan(PlusEditProject p, List<Duration> times, {Map<String, List<double>> curves = const {}}) {
  final out = <String, List<(int, Duration)>>{};
  for (final o in p.objects) {
    if (o.kind != PlusEditKind.video || o.path == null) continue;
    for (var i = 0; i < times.length; i++) {
      final t = times[i];
      if (o.start <= t && t < o.end) out.putIfAbsent(o.id, () => []).add((i, plusEditClampSource(o, plusEditSourceTime(o, t, curves: curves))));
    }
  }
  return out;
}

/// 素材の時刻を素材の中に収める (D-754): 素材の長さ(入れ物の長さ)は映像より少し長いことがあり、端ちょうどの
/// フレームは取れない(iOS は時刻の誤差 0 で取る)。終わりの [plusEditSourceTailGuard] 手前までにする。
const plusEditSourceTailGuard = Duration(milliseconds: 50);

Duration plusEditClampSource(PlusEditObject o, Duration t) {
  if (t < Duration.zero) return Duration.zero;
  final len = o.sourceLength;
  if (len == null || len <= plusEditSourceTailGuard) return t;
  final last = len - plusEditSourceTailGuard;
  return t > last ? last : t;
}

/// 取れなかったフレームを埋める (D-754、ユーザー指摘 2026-11-29「動画オブジェクトのせいで書き出せない」)。
/// 素材のフレーム取りは、取れなかった時刻を空のデータで返す(iOS / Android とも)。そのまま画像として読むと書き出し
/// ごと失敗するので: 同じ塊の直前のフレーム → 直後のフレーム → 前の塊の最後のフレーム([carry])の順に借りる。
/// どれも無ければ null(そのフレームではそのオブジェクトを描かない)。
List<Uint8List?> plusEditFillMissingFrames(List<Uint8List> shots, {Uint8List? carry}) {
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
/// 音に効かない(速さを変えた素材の音は [PlusEditProject.speedJobs] と同じく書き出し直したものを使う)。
List<pve.VideoAudioTrack> plusEditAudioTracks(PlusEditProject p, {Map<String, String> speedRendered = const {}}) => [
      for (final o in p.objects)
        // 速さを変化させているもの (D-745) の音は出さない(音の合成は速さを途中で変えられない)。
        if (o.path != null && ((o.kind == PlusEditKind.audio) || (o.kind == PlusEditKind.video && !o.audioSplit)) && o.volume > 0 && !o.speedAnimated)
          () {
            final key = PlusEditProject.speedKey(o);
            final rendered = speedRendered[key];
            final from = rendered != null ? Duration.zero : o.sourceIn;
            return pve.VideoAudioTrack(path: rendered ?? o.path!, volume: o.volume, audioStartTime: from, audioEndTime: from + o.length, startTime: o.start, endTime: o.end);
          }(),
    ];

/// [at] に見えるもの(絵になるオブジェクト)があるか (D-770、連番に書くコマを選ぶ)。
bool plusEditAnyVisible(PlusEditProject p, Duration at) => p.objects.any((o) =>
    o.isVisual && o.start <= at && at < o.end);

/// 書き出しの記録 (D-765): iPad で書き出しが進まない件を確かめるため、手順と時間を一時フォルダの `exedit_export.log` にも書く
/// (リリース版の print は端末の外から読めない。`devicectl device copy from` で `tmp/exedit_export.log` を吸い出す)。64KB を超えたら
/// 書き直す。
void plusEditLog(String msg) {
  final line = '${DateTime.now().toIso8601String()} exedit: $msg';
  debugPrint(line);
  final f = plusEditLogFile;
  if (f == null) return;
  try {
    final big = f.existsSync() && f.lengthSync() > 64 * 1024;
    f.writeAsStringSync('$line\n', mode: big ? FileMode.write : FileMode.append, flush: true);
  } catch (_) {}
}

/// 記録のファイル(画面が開くときに一時フォルダの下へ。テストでは null = 書かない)。
File? plusEditLogFile;

/// フレームの道で書き出す。[fps] は 60 まで。返すのは書き出したファイル。
Future<File> exportPlusEditFrames({
  required PlusEditProject project,
  required Directory workDir,
  required PlusEditSpecOf specOf,
  int fps = 30,
  PlusEditShaders? shaders,
  PlusEditPluginHooks? hooks,
  Map<String, List<double>> curves = const {},
  Map<String, String> speedRendered = const {},
  void Function(double progress)? onProgress,
  bool Function()? cancelled,
  String? sequenceDir,
}) async {
  // 直接の道 (D-918) が途中で失敗したら、前の道(PNG の連番)で頭からやり直す。
  Future<File> run(bool direct) => _exportPlusEditFrames(project: project, workDir: workDir, specOf: specOf, fps: fps, shaders: shaders, hooks: hooks, curves: curves, speedRendered: speedRendered, onProgress: onProgress, cancelled: cancelled, sequenceDir: sequenceDir, direct: direct);
  try {
    return await run(sequenceDir == null);
  } on DirectEncodeFailure catch (e) {
    plusEditLog('direct encode failed ($e), retry with PNG frames');
    return run(false);
  }
}

Future<File> _exportPlusEditFrames({
  required PlusEditProject project,
  required Directory workDir,
  required PlusEditSpecOf specOf,
  required int fps,
  PlusEditShaders? shaders,
  PlusEditPluginHooks? hooks,
  required Map<String, List<double>> curves,
  required Map<String, String> speedRendered,
  void Function(double progress)? onProgress,
  bool Function()? cancelled,
  String? sequenceDir,
  required bool direct,
}) async {
  // [sequenceDir] (D-770): mp4 にせず、透明なコマを `f<番号>.png` でこのフォルダへ(何も見えないコマは書かない)。返すのは
  // そのフォルダの道(File の形)。
  if (plusEditLimitError(project) != null) throw StateError('PlusEdit: longer than ${plusEditMaxDuration.inMinutes} minutes');
  final rate = fps.clamp(1, plusEditMaxFps);
  final out = plusEditOutputSize(project.canvas);
  plusEditLog('frames start fps=$rate out=${out.width.round()}x${out.height.round()} total=${project.duration.inMilliseconds}ms objects=${[for (final o in project.objects) '${o.kind.name}:${o.path?.split('.').last ?? '-'}'].join(',')}');
  final total = project.duration;
  final stamp = DateTime.now().microsecondsSinceEpoch;
  final dir = Directory('${workDir.path}/exedit-$stamp')..createSync(recursive: true);
  // 音声のオブジェクト (D-947): 合わせる音の標本を先に読む。
  await PlusEditAudioMeters.prepare(project, workDir);
  final chunks = <String>[];
  // オブジェクトごとの、最後に取れた素材のフレーム(次の塊の頭が取れなかったときに借りる、D-754)。
  final lastShot = <String, Uint8List>{};
  // 絵のオブジェクト (D-767): 一度だけ読み、フレームごとに写しを渡す。
  final stills = <String, ui.Image>{};
  for (final o in project.objects) {
    if (o.kind != PlusEditKind.image || o.path == null || o.sequenceFps != null) continue;
    try {
      final codec = await ui.instantiateImageCodec(await File(o.path!).readAsBytes());
      stills[o.id] = (await codec.getNextFrame()).image;
      codec.dispose();
    } catch (err) {
      plusEditLog('image ${o.id} $err');
    }
  }
  // 素材を揃える (D-769): 動画のオブジェクトごとに、使う範囲を H.264 の 1080p に(同じ素材・範囲は 1 本)。
  final normalized = <String, String>{};
  final videos = [for (final o in project.objects) if (o.kind == PlusEditKind.video && o.path != null) o];
  try {
    for (var i = 0; i < videos.length; i++) {
      final o = videos[i];
      final key = '${o.path}|${o.sourceIn.inMicroseconds}|${o.sourceSpan.inMicroseconds}';
      if (normalized.containsKey(key)) continue;
      if (cancelled?.call() ?? false) throw StateError('PlusEdit: export cancelled');
      final t0 = DateTime.now();
      final file = '${dir.path}/src$i.mp4';
      await runInForeground(() => pve.ProVideoEditor.instance.renderVideoToFile(file, plusEditNormalizeJob(o, id: 'exedit-$stamp-src$i')), log: plusEditLog);
      normalized[key] = file;
      plusEditLog('normalized ${o.id} ${DateTime.now().difference(t0).inMilliseconds}ms');
      onProgress?.call(0.05 * (i + 1) / videos.length);
    }
    String sourceOf(PlusEditObject o) => normalized['${o.path}|${o.sourceIn.inMicroseconds}|${o.sourceSpan.inMicroseconds}'] ?? o.path!;
    for (var from = Duration.zero; from < total; from += const Duration(seconds: plusEditChunkSeconds)) {
      // 止めたら (D-747) 次の塊から先は作らない。
      if (cancelled?.call() ?? false) throw StateError('PlusEdit: export cancelled');
      final to = from + const Duration(seconds: plusEditChunkSeconds) < total ? from + const Duration(seconds: plusEditChunkSeconds) : total;
      final times = plusEditFrameTimes(from, to, rate);
      if (times.isEmpty) continue;
      // 素材のフレームを取る(オブジェクトごとにまとめて)。
      final plan = plusEditFramePlan(project, times, curves: curves);
      final frames = List.generate(times.length, (_) => <String, ui.Image>{});
      final chunkStart = DateTime.now();
      final chunkShare = (to - from).inMicroseconds / total.inMicroseconds;
      final base = from.inMicroseconds / total.inMicroseconds;
      for (final e in plan.entries) {
        final o = project.byId(e.key)!;
        // 素材のフレームは小分けに取る (D-765): iPad の動画(HEVC)は時刻ちょうどのフレームを 1 枚ずつ解くので遅く、
        // 塊ごとにまとめて頼むと、その間ずっと進み具合が止まって見えた。小分けにするたびに進み具合を出し、止めるのも効く。
        final shots = <Uint8List>[];
        for (var k = 0; k < e.value.length; k += plusEditThumbBatch) {
          if (cancelled?.call() ?? false) throw StateError('PlusEdit: export cancelled');
          final part = e.value.sublist(k, math.min(e.value.length, k + plusEditThumbBatch));
          final t0 = DateTime.now();
          final src = sourceOf(o);
          final viaNormalized = src != o.path;
          Future<List<Uint8List>> ask(Duration wait) => pve.ProVideoEditor.instance
              .getThumbnails(pve.ThumbnailConfigs(
                video: pve.EditorVideo.file(src),
                outputSize: out,
                boxFit: pve.ThumbnailBoxFit.contain,
                timestamps: [for (final (_, t) in part) viaNormalized ? plusEditNormalizedTime(o, t) : t],
                outputFormat: pve.ThumbnailFormat.jpeg,
              ))
              .timeout(wait);
          List<Uint8List> got;
          try {
            got = await ask(plusEditThumbTimeout);
          } on TimeoutException {
            // 返ってこない (D-769): 次の呼び出しは返る(iPad の記録)ので、一度だけ頼み直す。それもだめなら前後のフレームで埋める。
            plusEditLog('thumbs timeout ${o.id} at ${k + part.length}, retry');
            try {
              got = await ask(plusEditThumbRetryTimeout);
            } on TimeoutException {
              plusEditLog('thumbs timeout again ${o.id} at ${k + part.length}');
              got = const [];
            }
          }
          shots.addAll(got);
          for (var m = got.length; m < part.length; m++) {
            shots.add(Uint8List(0));
          }
          plusEditLog('thumbs ${o.id} ${k + part.length}/${e.value.length} empty=${got.where((b) => b.isEmpty).length} ${DateTime.now().difference(t0).inMilliseconds}ms');
          onProgress?.call(0.05 + (base + chunkShare * 0.5 * (k + part.length) / e.value.length / plan.length).clamp(0.0, 1.0) * 0.85);
        }
        final filled = plusEditFillMissingFrames(shots, carry: lastShot[o.id]);
        for (var k = 0; k < filled.length && k < e.value.length; k++) {
          final bytes = filled[k];
          if (bytes == null) continue;
          try {
            final codec = await ui.instantiateImageCodec(bytes);
            frames[e.value[k].$1][o.id] = (await codec.getNextFrame()).image;
            codec.dispose();
            lastShot[o.id] = bytes;
          } catch (err) {
            plusEditLog('frame ${o.id}@${e.value[k].$2.inMilliseconds}ms $err');
          }
        }
      }
      for (final e in stills.entries) {
        final o = project.byId(e.key)!;
        for (var i = 0; i < times.length; i++) {
          if (o.start <= times[i] && times[i] < o.end) frames[i][o.id] = e.value.clone();
        }
      }
      // 連番の絵 (D-770): そのコマのファイルを読む(無いコマは描かない)。
      for (final o in project.objects) {
        if (o.kind != PlusEditKind.image || o.sequenceFps == null) continue;
        for (var i = 0; i < times.length; i++) {
          final f = o.sequenceFrameAt(times[i]);
          if (f == null || !File(f).existsSync()) continue;
          try {
            final codec = await ui.instantiateImageCodec(await File(f).readAsBytes());
            frames[i][o.id] = (await codec.getNextFrame()).image;
            codec.dispose();
          } catch (err) {
            plusEditLog('sequence ${o.id} $f $err');
          }
        }
      }
      plusEditLog('chunk ${chunks.length} thumbs done ${DateTime.now().difference(chunkStart).inMilliseconds}ms');
      // 1 フレームずつ描いて PNG に。直接の道 (D-918) では、描いた絵をそのままハードウェアエンコーダーへ。
      final files = <pve.StopMotionFrame>[];
      final paths = <String>[];
      final chunkPath = '${dir.path}/chunk${chunks.length}.mp4';
      DirectFrameSink? sink;
      if (direct && sequenceDir == null) {
        sink = await DirectFrameSink.open(chunkPath, out, rate.toDouble());
        // 開けなければ、この書き出しの残りは PNG の連番で。
        if (sink == null) direct = false;
      }
      for (var i = 0; i < times.length; i++) {
        if (sequenceDir != null && !plusEditAnyVisible(project, times[i])) {
          for (final f in frames[i].values) {
            f.dispose();
          }
          continue;
        }
        final img = await renderPlusEditFrame(project: project, at: times[i], out: out, frames: frames[i], specOf: specOf, shaders: shaders, hooks: hooks, curves: curves, transparent: sequenceDir != null);
        if (sink != null) {
          for (final f in frames[i].values) {
            f.dispose();
          }
          try {
            await sink.add(img);
          } on DirectEncodeFailure {
            await sink.cancel();
            rethrow;
          }
          onProgress?.call(0.05 + (base + chunkShare * (plan.isEmpty ? 0.0 : 0.5) + chunkShare * (plan.isEmpty ? 1.0 : 0.5) * (i + 1) / times.length).clamp(0.0, 1.0) * 0.85);
          continue;
        }
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        img.dispose();
        for (final f in frames[i].values) {
          f.dispose();
        }
        if (sequenceDir != null) {
          await File(plusEditSequenceFrame(sequenceDir, (times[i].inMicroseconds * rate / 1000000).round())).writeAsBytes(png!.buffer.asUint8List(), flush: true);
          onProgress?.call(0.05 + (base + chunkShare * (plan.isEmpty ? 0.0 : 0.5) + chunkShare * (plan.isEmpty ? 1.0 : 0.5) * (i + 1) / times.length).clamp(0.0, 1.0) * 0.95);
          continue;
        }
        final file = File('${dir.path}/f${chunks.length}-$i.png');
        await file.writeAsBytes(png!.buffer.asUint8List(), flush: true);
        files.add(pve.StopMotionFrame(image: pve.EditorLayerImage.file(file.path)));
        paths.add(file.path);
        onProgress?.call(0.05 + (base + chunkShare * (plan.isEmpty ? 0.0 : 0.5) + chunkShare * (plan.isEmpty ? 1.0 : 0.5) * (i + 1) / times.length).clamp(0.0, 1.0) * 0.85);
      }
      plusEditLog('chunk ${chunks.length} frames done ${DateTime.now().difference(chunkStart).inMilliseconds}ms');
      if (sequenceDir != null) continue;
      final chunk = chunkPath;
      if (sink != null) {
        try {
          await sink.finish();
        } on DirectEncodeFailure {
          await sink.cancel();
          rethrow;
        }
        chunks.add(chunk);
        plusEditLog('chunk ${chunks.length - 1} encoded directly ${DateTime.now().difference(chunkStart).inMilliseconds}ms');
        continue;
      }
      await runInForeground(() => pve.ProVideoEditor.instance.renderStopMotionToFile(chunk, pve.StopMotionRenderData(id: 'exedit-$stamp-${chunks.length}', frames: files, frameRate: rate.toDouble(), resolution: out)), log: plusEditLog);
      for (final path in paths) {
        try {
          File(path).deleteSync();
        } catch (_) {}
      }
      chunks.add(chunk);
      plusEditLog('chunk ${chunks.length - 1} encoded ${DateTime.now().difference(chunkStart).inMilliseconds}ms');
    }
    if (sequenceDir != null) {
      onProgress?.call(1);
      return File(sequenceDir);
    }
    if (chunks.isEmpty) throw StateError('PlusEdit: nothing to export');
    plusEditLog('joining ${chunks.length} chunks');
    final result = File('${workDir.path}/exedit-$stamp.mp4');
    await runInForeground(() => pve.ProVideoEditor.instance.renderVideoToFile(
      result.path,
      pve.VideoRenderData(
        id: 'exedit-$stamp-join',
        videoSegments: [for (final c in chunks) pve.VideoSegment(video: pve.EditorVideo.file(c))],
        audioTracks: plusEditAudioTracks(project, speedRendered: speedRendered),
        outputFormat: pve.VideoOutputFormat.mp4,
      ),
    ), log: plusEditLog);
    onProgress?.call(1);
    return result;
  } finally {
    for (final s in stills.values) {
      s.dispose();
    }
    try {
      dir.deleteSync(recursive: true);
    } catch (e) {
      plusEditLog('cleanup $e');
    }
  }
}

/// 透明なコマを動画に重ねる (D-770、通常の編集の書き出し): [video] の上に [dir] の連番(`f<番号>.png`、[fps])を、動画いっぱいに。
/// [trimStart] = 動画を頭から切ったぶん(コマの番号は切る前の時刻)。フレームの道(D-717)で書き出し、mp4 の中身を返す。
Future<Uint8List> plusEditCompositeSequence({
  required File video,
  required String dir,
  required double fps,
  required Directory workDir,
  Duration trimStart = Duration.zero,
  ui.Offset center = const ui.Offset(0.5, 0.5),
  double scale = 1,
  double rotation = 0,
  bool flipX = false,
  bool flipY = false,
  void Function(double progress)? onProgress,
  bool Function()? cancelled,
}) async {
  // [center] / [scale] / [rotation](度)/ 反転 (D-773): 通常の編集でオブジェクトとして動かした位置・大きさ・向き。中心は動画の
  // 幅 / 高さに対する割合、大きさ 1 = 動画いっぱい。
  final meta = await pve.ProVideoEditor.instance.getMetadata(pve.EditorVideo.file(video.path));
  final len = meta.duration;
  final project = PlusEditProject(canvas: meta.resolution, objects: [
    PlusEditObject(id: 'base', kind: PlusEditKind.video, layer: 0, start: Duration.zero, length: len, path: video.path, sourceLength: len),
    PlusEditObject(id: 'overlay', kind: PlusEditKind.image, layer: 1, start: Duration.zero, length: len, path: dir, sourceIn: trimStart, sequenceFps: fps, x: center.dx - scale / 2, y: center.dy - scale / 2, scale: scale, rotation: rotation, flipX: flipX, flipY: flipY),
  ]);
  final out = await exportPlusEditFrames(project: project, workDir: workDir, specOf: plusEditBuiltinSpec, fps: fps.round().clamp(1, plusEditMaxFps), onProgress: onProgress, cancelled: cancelled);
  try {
    return await out.readAsBytes();
  } finally {
    try {
      out.deleteSync();
    } catch (_) {}
  }
}
