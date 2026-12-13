import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/plugins/media_render_job.dart';
import 'package:rasq_frame_encoder/rasq_frame_encoder.dart';

class _Fake implements RasqFrameEncoderBackend {
  final starts = <Map<String, Object?>>[];
  int frames = 0;
  bool finished = false;
  bool cancelled = false;
  int failAt = -1;

  @override
  Future<int> start(Map<String, Object?> args) async {
    starts.add(args);
    return 1;
  }

  @override
  Future<void> frame(Map<String, Object?> args) async {
    if (args['index'] == failAt) throw StateError('encoder broke');
    await Future<void>.delayed(Duration.zero);
    frames++;
  }

  @override
  Future<void> finish(Map<String, Object?> args) async => finished = true;

  @override
  Future<void> cancel(Map<String, Object?> args) async => cancelled = true;
}

/// D-923: media.render.* のコマを端末のエンコーダーへ。追いついたら続きを促し、終わりで動画を渡す。
void main() {
  late _Fake fake;
  late Directory dir;
  setUp(() {
    fake = _Fake();
    RasqFrameEncoder.backend = fake;
    dir = Directory.systemTemp.createTempSync('render-job');
  });
  tearDown(() {
    RasqFrameEncoder.backend = null;
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  Uint8List frame() => Uint8List(16 * 16 * 4);

  test('8 コマ書き終えたら 1 回だけ続きを促し、終わりで動画と長さを渡す', () async {
    final nexts = <int>[];
    final done = <({File? file, String? error, int frames, int ms})>[];
    final job = MediaRenderJob(
      session: 1,
      spec: const {'width': 16, 'height': 16, 'fps': 25, 'token': 't', 'name': 'a.mp4'},
      path: '${dir.path}/out.mp4',
      onNext: nexts.add,
      onDone: ({file, error, required frames, required durationMs}) => done.add((file: file, error: error, frames: frames, ms: durationMs)),
    );
    for (var i = 0; i < 8; i++) {
      job.addFrame(frame());
    }
    await pumpEventQueue();
    expect(nexts, [8], reason: 'まとめて届いたコマを書き終えたら 1 回');
    job.addFrame(frame());
    job.addFrame(frame());
    await job.end(cancel: false);
    expect(nexts, [8], reason: '終わりのあとは促さない');
    expect(fake.frames, 10);
    expect(fake.finished, isTrue);
    expect(done.single.frames, 10);
    expect(done.single.ms, 400);
    expect(done.single.error, isNull);
    expect(done.single.file!.path, endsWith('out.mp4'));
    expect(job.token, 't');
    expect(job.name, 'a.mp4');
    // 既定のビットレートは大きさから(16x16 は下限)。
    expect(fake.starts.single['bitrate'], MediaRenderJob.defaultBitrate(16, 16));
    expect(MediaRenderJob.defaultBitrate(1920, 1080), 1920 * 1080 * 6);
  });

  test('取り消しはエンコーダーを捨て、動画を渡さない', () async {
    String? err = 'unset';
    File? out;
    final job = MediaRenderJob(
      session: 2,
      spec: const {'width': 16, 'height': 16, 'fps': 30},
      path: '${dir.path}/c.mp4',
      onNext: (_) {},
      onDone: ({file, error, required frames, required durationMs}) {
        out = file;
        err = error;
      },
    );
    job.addFrame(frame());
    await job.end(cancel: true);
    expect(fake.cancelled, isTrue);
    expect(out, isNull);
    expect(err, isNull, reason: '取り消しは失敗ではない');
  });

  test('エンコーダーが落ちたら失敗として知らせる', () async {
    fake.failAt = 1;
    String? err;
    final job = MediaRenderJob(
      session: 3,
      spec: const {'width': 16, 'height': 16},
      path: '${dir.path}/f.mp4',
      onNext: (_) {},
      onDone: ({file, error, required frames, required durationMs}) => err = error,
    );
    for (var i = 0; i < 3; i++) {
      job.addFrame(frame());
    }
    await job.end(cancel: false);
    expect(err, contains('encoder broke'));
    expect(fake.cancelled, isTrue);
  });
}
