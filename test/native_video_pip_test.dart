import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/media/native_video_pip.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('rasq/native_pip');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('投稿の小窓は再生位置と速度を端末のプレーヤーに渡す', () async {
    MethodCall? request;
    messenger.setMockMethodCallHandler(channel, (call) async {
      request = call;
      return true;
    });
    final url = Uri.https('example.test', '/video.mp4');
    expect(await NativeVideoPip.start(url: url, position: const Duration(seconds: 12), speed: 1.5), isTrue);
    expect(request!.method, 'start');
    expect(request!.arguments, {'url': url.toString(), 'position': 12000, 'speed': 1.5, 'pip': true});
  });

  test('設定動画の開始拒否と OS 設定を開く操作は別の結果を返す', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'start') throw PlatformException(code: 'unavailable');
      return true;
    });
    expect(await NativeVideoPip.start(guide: 'ios-safari'), isFalse);
    expect(await NativeVideoPip.openSettings('ios-safari'), isTrue);
    expect(calls.map((c) => c.method), ['start', 'settings']);
    expect(calls.first.arguments, {'guide': 'ios-safari', 'position': 0, 'speed': 1.0, 'pip': true});
    expect(calls.last.arguments, 'ios-safari');
  });
}
