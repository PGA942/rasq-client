import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_frame_encoder/rasq_frame_encoder.dart';

class _Fake implements RasqFrameEncoderBackend {
  final calls = <String>[];
  @override
  Future<int> start(Map<String, Object?> args) async {
    calls.add('start ${args['width']}x${args['height']}@${args['fps']}');
    return 3;
  }

  @override
  Future<void> frame(Map<String, Object?> args) async => calls.add('frame ${args['id']}#${args['index']}');
  @override
  Future<void> finish(Map<String, Object?> args) async => calls.add('finish ${args['id']}');
  @override
  Future<void> cancel(Map<String, Object?> args) async => calls.add('cancel ${args['id']}');
}

/// D-918: 生の RGBA をハードウェアエンコーダーへ流す口の約束(端末の実装は integration_test で)。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Fake fake;
  setUp(() => RasqFrameEncoder.backend = fake = _Fake());
  tearDown(() => RasqFrameEncoder.backend = null);

  test('順番に番号を付けて渡し、閉じたらもう受け取らない', () async {
    final e = await RasqFrameEncoder.start(path: '/tmp/a.mp4', width: 4, height: 2, fps: 30);
    await e.addFrame(Uint8List(32));
    await e.addFrame(Uint8List(32));
    expect(e.frameCount, 2);
    await e.finish();
    await e.finish(); // 2 度目は何もしない
    expect(fake.calls, ['start 4x2@30.0', 'frame 3#0', 'frame 3#1', 'finish 3']);
    expect(() => e.addFrame(Uint8List(32)), throwsStateError);
  });

  test('大きさは偶数だけ、バイト数が合わなければ断る', () async {
    expect(() => RasqFrameEncoder.start(path: '/tmp/a.mp4', width: 5, height: 2, fps: 30), throwsArgumentError);
    final e = await RasqFrameEncoder.start(path: '/tmp/a.mp4', width: 4, height: 2, fps: 30);
    expect(() => e.addFrame(Uint8List(31)), throwsArgumentError);
    await e.cancel();
    expect(fake.calls.last, 'cancel 3');
  });

  test('端末の実装が無ければ UnsupportedError(呼ぶ側は前の道へ)', () async {
    RasqFrameEncoder.backend = null;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    // テストの環境にはプラグインが無い(MissingPluginException → UnsupportedError)。
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('io.rasq/frame_encoder'), null);
    await expectLater(RasqFrameEncoder.start(path: '/tmp/a.mp4', width: 4, height: 2, fps: 30), throwsUnsupportedError);
  });
}
