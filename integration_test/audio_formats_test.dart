import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:pro_video_editor/pro_video_editor.dart' as pve;
import 'package:rasq_client/features/media/audio_visualizer_video.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_export.dart' show plusEditLog, plusEditLogFile;

/// D-942: m4a / aac / caf などの音声を、音声の動画化(全画面メディア編集)と PlusEdit の音声トラックで書き出せるか。
/// 素材は `--dart-define=RASQ_AUDIO_DIR=<フォルダー>` に置く(無ければ飛ばす)。macOS なら
/// `afconvert -f m4af -d aac src.wav a.m4a` / `-f adts -d aac … a.aac` / `-f caff -d aac … a.caf` / `-f m4af -d alac … alac.m4a` で作れる。
/// 2026-12-17 に macOS で 5 つとも通った(このときの書き出しの失敗は、m4a が `video/mp4` として渡り動画として開いていたため)。
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const dirPath = String.fromEnvironment('RASQ_AUDIO_DIR');
  final skip = dirPath.isEmpty || !Directory(dirPath).existsSync();

  for (final name in ['a.m4a', 'a.aac', 'a.caf', 'alac.m4a', 'src.wav']) {
    testWidgets('音声 → 動画: $name', skip: skip, (tester) async {
      await tester.runAsync(() async {
        final work = await Directory.systemTemp.createTemp('rasq-audio');
        plusEditLogFile = File('${work.path}/log.txt');
        final src = File('$dirPath/$name');
        expect(src.existsSync(), isTrue, reason: src.path);
        // 全画面メディア編集と同じく、一時ファイルに写してから(拡張子はそのまま)。
        final audio = await src.copy('${work.path}/rasq_edit_1.${name.split('.').last}');
        Object? err;
        try {
          final meta = await pve.ProVideoEditor.instance.getMetadata(pve.EditorVideo.file(audio.path));
          // ignore: avoid_print
          print('$name meta: duration=${meta.duration} res=${meta.resolution}');
          final pcm = await loadAudioPcm(audio, work);
          // ignore: avoid_print
          print('$name pcm: ${pcm.sampleRate}Hz dur=${pcm.duration}');
          final preview = await buildAudioVisualizerVideo(audio: audio, pcm: pcm, workDir: work, preview: true);
          expect(preview.existsSync(), isTrue);
          // PlusEdit の音声トラックと同じ指定(メタデータの長さぶん)。
          final out = '${work.path}/mux.mp4';
          await pve.ProVideoEditor.instance.renderVideoToFile(
            out,
            pve.VideoRenderData(
              id: 'audio-fmt-$name',
              videoSegments: [pve.VideoSegment(video: pve.EditorVideo.file(preview.path))],
              audioTracks: [pve.VideoAudioTrack(path: audio.path, volume: 1, audioStartTime: Duration.zero, audioEndTime: meta.duration, startTime: Duration.zero, endTime: meta.duration)],
              outputFormat: pve.VideoOutputFormat.mp4,
            ),
          );
          expect(File(out).existsSync(), isTrue);
        } catch (e, st) {
          err = e;
          // ignore: avoid_print
          print('$name FAILED: $e\n$st');
        } finally {
          // ignore: avoid_print
          print('--- log $name ---\n${plusEditLogFile!.existsSync() ? plusEditLogFile!.readAsStringSync() : ''}');
          plusEditLog('end');
        }
        expect(err, isNull);
      });
    });
  }
}
