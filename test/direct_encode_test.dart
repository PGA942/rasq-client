import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/media/direct_encode.dart';
import 'package:rasq_frame_encoder/rasq_frame_encoder.dart';

class _Fake implements RasqFrameEncoderBackend {
  final starts = <Map<String, Object?>>[];
  final frames = <int>[];
  final firstPixels = <List<int>>[];
  bool finished = false;
  bool cancelled = false;
  int failAt = -1;

  @override
  Future<int> start(Map<String, Object?> args) async {
    starts.add(args);
    return 7;
  }

  @override
  Future<void> frame(Map<String, Object?> args) async {
    final i = args['index']! as int;
    if (i == failAt) throw StateError('encoder broke');
    frames.add(i);
    firstPixels.add((args['rgba']! as Uint8List).sublist(0, 4));
  }

  @override
  Future<void> finish(Map<String, Object?> args) async => finished = true;
  @override
  Future<void> cancel(Map<String, Object?> args) async => cancelled = true;
}

Future<ui.Image> solid(Color c, {int w = 4, int h = 2}) async {
  final rec = ui.PictureRecorder();
  ui.Canvas(rec).drawRect(Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), Paint()..color = c);
  final pic = rec.endRecording();
  final img = await pic.toImage(w, h);
  pic.dispose();
  return img;
}

/// D-918: 描いた絵を生の RGBA でそのままエンコーダーへ(PNG を作らない)。
void main() {
  late _Fake fake;
  setUp(() {
    fake = _Fake();
    RasqFrameEncoder.backend = fake;
  });
  tearDown(() => RasqFrameEncoder.backend = null);

  test('順番に RGBA を渡して閉じる', () async {
    final sink = (await DirectFrameSink.open('/tmp/x.mp4', const Size(4, 2), 25))!;
    expect(fake.starts.single, containsPair('fps', 25.0));
    await sink.add(await solid(const Color(0xFFFF0000)));
    await sink.add(await solid(const Color(0xFF00FF00)));
    await sink.finish();
    expect(fake.frames, [0, 1]);
    expect(fake.firstPixels, [
      [255, 0, 0, 255],
      [0, 255, 0, 255],
    ]);
    expect(fake.finished, isTrue);
  });

  test('奇数の大きさ・切ってあるときは使わない(PNG の道へ)', () async {
    expect(await DirectFrameSink.open('/tmp/x.mp4', const Size(5, 2), 25), isNull);
    directEncodeEnabled = false;
    addTearDown(() => directEncodeEnabled = true);
    expect(await DirectFrameSink.open('/tmp/x.mp4', const Size(4, 2), 25), isNull);
    expect(fake.starts, isEmpty);
  });

  test('エンコーダーが途中で失敗したら DirectEncodeFailure(呼び出し側が PNG でやり直す)', () async {
    fake.failAt = 0;
    final sink = (await DirectFrameSink.open('/tmp/x.mp4', const Size(4, 2), 25))!;
    await sink.add(await solid(const Color(0xFFFF0000)));
    await expectLater(sink.finish(), throwsA(isA<DirectEncodeFailure>()));
  });

  test('大きさの違う絵は失敗', () async {
    final sink = (await DirectFrameSink.open('/tmp/x.mp4', const Size(4, 2), 25))!;
    await expectLater(sink.add(await solid(const Color(0xFFFF0000), w: 6)), throwsA(isA<DirectEncodeFailure>()));
  });
}
