import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:pro_video_editor/pro_video_editor.dart' as pve;
import 'package:rasq_client/features/media/audio_visualizer_video.dart';
import 'package:rasq_client/features/media/direct_encode.dart';
import 'package:rasq_client/features/plugins/media_render_job.dart';
import 'package:plugin_runtime/plugin_runtime.dart';
import 'package:plugin_runtime/src/wasm_worker.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';
import 'dart:convert';
import 'dart:async';

/// D-918: 端末のハードウェアエンコーダーに生の RGBA を流して、mp4 ができて長さが合うか(macOS / iOS / Android の実機で)。
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('RGBA のフレームから mp4 を作る', (tester) async {
    await tester.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('rasq-enc');
      final path = '${dir.path}/out.mp4';
      const size = Size(640, 360);
      final sink = await DirectFrameSink.open(path, size, 30);
      expect(sink, isNotNull);
      final clock = Stopwatch()..start();
      for (var i = 0; i < 90; i++) {
        final rec = ui.PictureRecorder();
        final c = ui.Canvas(rec);
        c.drawRect(Offset.zero & size, Paint()..color = HSVColor.fromAHSV(1, i * 4.0, 0.8, 0.9).toColor());
        c.drawCircle(Offset(i * 7.0, 180), 40, Paint()..color = const Color(0xFFFFFFFF));
        final pic = rec.endRecording();
        await sink!.add(await pic.toImage(640, 360));
        pic.dispose();
      }
      await sink!.finish();
      final ms = clock.elapsedMilliseconds;
      final bytes = await File(path).readAsBytes();
      expect(bytes.length, greaterThan(1000));
      expect(String.fromCharCodes(Uint8List.sublistView(bytes, 4, 8)), 'ftyp');
      final meta = await pve.ProVideoEditor.instance.getMetadata(pve.EditorVideo.file(path));
      // ignore: avoid_print
      print('direct encode: 90 frames in ${ms}ms, ${bytes.length} bytes, ${meta.duration.inMilliseconds}ms, ${meta.resolution}');
      expect(meta.duration.inMilliseconds, closeTo(3000, 150));
      expect(meta.resolution.width, 640);
      expect(meta.resolution.height, 360);
      await dir.delete(recursive: true);
    });
  });

  testWidgets('前の道(PNG → StopMotion)との比較 1280x720 × 150', (tester) async {
    await tester.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('rasq-enc-cmp');
      const size = Size(1280, 720);
      Future<ui.Image> frame(int i) async {
        final rec = ui.PictureRecorder();
        final c = ui.Canvas(rec);
        c.drawRect(Offset.zero & size, Paint()..color = HSVColor.fromAHSV(1, i * 2.0, 0.8, 0.9).toColor());
        for (var b = 0; b < 64; b++) {
          c.drawRect(Rect.fromLTWH(b * 20.0, 720 - (b * 37 + i * 11) % 500, 16, 500), Paint()..color = const Color(0xFFFFFFFF));
        }
        final pic = rec.endRecording();
        final img = await pic.toImage(1280, 720);
        pic.dispose();
        return img;
      }

      var clock = Stopwatch()..start();
      final sink = (await DirectFrameSink.open('${dir.path}/direct.mp4', size, 30))!;
      for (var i = 0; i < 150; i++) {
        await sink.add(await frame(i));
      }
      await sink.finish();
      final direct = clock.elapsedMilliseconds;

      clock = Stopwatch()..start();
      final frames = <pve.StopMotionFrame>[];
      for (var i = 0; i < 150; i++) {
        final img = await frame(i);
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        img.dispose();
        final f = File('${dir.path}/f$i.png');
        await f.writeAsBytes(png!.buffer.asUint8List(), flush: true);
        frames.add(pve.StopMotionFrame(image: pve.EditorLayerImage.file(f.path)));
      }
      final pngMs = clock.elapsedMilliseconds;
      await pve.ProVideoEditor.instance.renderStopMotionToFile('${dir.path}/png.mp4', pve.StopMotionRenderData(id: 'cmp', frames: frames, frameRate: 30, resolution: size, fit: pve.StopMotionFit.stretch, outputFormat: pve.VideoOutputFormat.mp4, bitrate: 12000000));
      final old = clock.elapsedMilliseconds;
      // ignore: avoid_print
      print('compare 1280x720x150: direct ${direct}ms / PNG ${old}ms (PNG frames ${pngMs}ms + encode ${old - pngMs}ms)');
      await dir.delete(recursive: true);
    });
  });

  testWidgets('音声の動画化を最後まで(直接の道 → 音声を重ねる)', (tester) async {
    await tester.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('rasq-enc-audio');
      // 4 秒の 440Hz の WAV(16bit モノラル 24kHz)。
      const rate = 24000, secs = 4;
      final pcm = Int16List(rate * secs);
      for (var i = 0; i < pcm.length; i++) {
        pcm[i] = (8000 * math.sin(2 * math.pi * 440 * i / rate)).round();
      }
      final b = BytesBuilder()
        ..add('RIFF'.codeUnits)
        ..add((ByteData(4)..setUint32(0, 36 + pcm.lengthInBytes, Endian.little)).buffer.asUint8List())
        ..add('WAVEfmt '.codeUnits)
        ..add((ByteData(20)
              ..setUint32(0, 16, Endian.little)
              ..setUint16(4, 1, Endian.little)
              ..setUint16(6, 1, Endian.little)
              ..setUint32(8, rate, Endian.little)
              ..setUint32(12, rate * 2, Endian.little)
              ..setUint16(16, 2, Endian.little)
              ..setUint16(18, 16, Endian.little))
            .buffer
            .asUint8List())
        ..add('data'.codeUnits)
        ..add((ByteData(4)..setUint32(0, pcm.lengthInBytes, Endian.little)).buffer.asUint8List())
        ..add(pcm.buffer.asUint8List());
      final wav = File('${dir.path}/tone.wav')..writeAsBytesSync(b.toBytes());
      AudioBuildTimings? timings;
      final clock = Stopwatch()..start();
      final video = await buildAudioVisualizerVideo(audio: wav, pcm: AudioPcm.parseWav(wav.readAsBytesSync()), workDir: dir, title: 'tone', onTimings: (t) => timings = t);
      final meta = await pve.ProVideoEditor.instance.getMetadata(pve.EditorVideo.file(video.path));
      // ignore: avoid_print
      print('audio video: ${clock.elapsedMilliseconds}ms ${timings?.frameCount} frames frames=${timings?.frames.inMilliseconds}ms encode=${timings?.encode.inMilliseconds}ms mux=${timings?.mux.inMilliseconds}ms -> ${meta.duration.inMilliseconds}ms ${meta.resolution}');
      expect(meta.duration.inMilliseconds, closeTo(4000, 250));
      // 下見 (優先 2): 小さく・コマを減らして、拡大せずに。
      final clock2 = Stopwatch()..start();
      final preview = await buildAudioVisualizerVideo(audio: wav, pcm: AudioPcm.parseWav(wav.readAsBytesSync()), workDir: dir, title: 'tone', preview: true);
      final pm = await pve.ProVideoEditor.instance.getMetadata(pve.EditorVideo.file(preview.path));
      // ignore: avoid_print
      print('audio preview: ${clock2.elapsedMilliseconds}ms -> ${pm.duration.inMilliseconds}ms ${pm.resolution}');
      expect(pm.resolution, const Size(960, 540));
      expect(pm.duration.inMilliseconds, closeTo(4000, 250));
      await dir.delete(recursive: true);
    });
  });

  // D-923 (契約 v0.32): プラグインがランタイムの GPU で描いたコマ → ワーカー → 端末のエンコーダー。
  testWidgets('media.render: GPU で描いたコマを VideoToolbox で mp4 に', (tester) async {
    Map<String, Object?> req(String fn, Map<String, Object?> args) => {'schema': 'rasq.hostfn/1', 'callId': 'c', 'fn': fn, 'args': args};
    Uint8List guest(List<Map<String, Object?>> requests) {
      final datas = StringBuffer();
      final calls = StringBuffer();
      var off = 0;
      for (final r in requests) {
        final bytes = utf8.encode(jsonEncode(r));
        datas.writeln('(data (i32.const $off) "${bytes.map((b) => '\\${b.toRadixString(16).padLeft(2, '0')}').join()}")');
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

    const wgsl = '@group(0) @binding(0) var<storage, read> input: array<u32>;\n'
        '@group(0) @binding(1) var<storage, read_write> output: array<u32>;\n'
        '@compute @workgroup_size(8, 8) fn main(@builtin(global_invocation_id) id: vec3<u32>) {\n'
        '  let w = input[1]; let h = input[2];\n'
        '  if (id.x >= w || id.y >= h) { return; }\n'
        '  let t = f32(input[0]) / 60.0;\n'
        '  output[id.y * w + id.x] = pack4x8unorm(vec4<f32>(f32(id.x) / f32(w), f32(id.y) / f32(h), 0.5 + 0.5 * sin(t * 6.28), 1.0));\n'
        '}';
    // begin と finish はそれぞれ 1 回の call、コマは「続きを」の call ごとに 8 コマ(60 コマ = 2 秒、30fps)。
    final begin = req('media.render.begin', {'width': 1280, 'height': 720, 'fps': 30, 'wgsl': wgsl, 'token': 't'});
    final frame8 = req('media.render.frame', {'session': 1, 'count': 8});
    final frame4 = req('media.render.frame', {'session': 1, 'count': 4});
    final finish = req('media.render.finish', {'session': 1});
    final clock = Stopwatch()..start();
    final worker = await WasmPluginWorker.spawn(WasmWorkerConfig(wasmBytes: guest([begin, frame8, frame8, frame8, frame8, frame8, frame8, frame8, frame4, finish]), gpuCompute: true, permissions: const {RasqPermissions.gpuMl}));
    addTearDown(worker.dispose);
    await worker.openMediaRender();
    final dir = Directory.systemTemp.createTempSync('media-render');
    final done = Completer<({File? file, String? error, int frames, int ms})>();
    MediaRenderJob? job;
    worker.frameEvents.listen((e) {
      switch (e['event']) {
        case 'begin':
          job = MediaRenderJob(
            session: 1,
            spec: (e['spec'] as Map).cast<String, Object?>(),
            path: '${dir.path}/r.mp4',
            onNext: (_) {},
            onDone: ({file, error, required frames, required durationMs}) => done.complete((file: file, error: error, frames: frames, ms: durationMs)),
          );
        case 'frame':
          job!.addFrame(e['rgba'] as Uint8List);
        case 'finish' || 'cancel':
          job!.end(cancel: e['event'] == 'cancel');
      }
    });
    final r = jsonDecode(await worker.call(fn: 'go', argsJson: '{}', callId: 'x')) as Map;
    expect(r['ok'], isTrue, reason: '$r');
    final gpuMs = clock.elapsedMilliseconds;
    final out = await tester.runAsync(() => done.future.timeout(const Duration(seconds: 60)));
    expect(out!.error, isNull);
    final meta = await tester.runAsync(() => pve.ProVideoEditor.instance.getMetadata(pve.EditorVideo.file(out.file!.path)));
    // ignore: avoid_print
    print('media.render: 60 frames 1280x720 gpu+worker ${gpuMs}ms, total ${clock.elapsedMilliseconds}ms -> ${meta!.duration.inMilliseconds}ms ${meta.resolution}');
    expect(out.frames, 60);
    expect(meta.resolution, const Size(1280, 720));
    expect(meta.duration.inMilliseconds, closeTo(2000, 150));
    dir.deleteSync(recursive: true);
  });
}
