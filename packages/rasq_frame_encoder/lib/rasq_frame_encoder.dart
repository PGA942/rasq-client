import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 描いたフレーム(RGBA、行ごと、1 画素 4 バイト)を、そのまま端末のハードウェアエンコーダーへ流して H.264 の mp4 にする (D-918)。
///
/// 前は 1 コマずつ PNG に圧縮して一時ファイルに書き、エンコーダーがまた読んで展開していた。ここでは Flutter が GPU で描いた絵を
/// 読み戻した生の画素をそのまま渡す(iOS / macOS = AVAssetWriter(VideoToolbox)、Android = MediaCodec)。音声は付けない(無音の動画)。
///
/// 使えない端末(Web・Windows・Linux・テスト)では [RasqFrameEncoder.start] が [UnsupportedError] を投げるので、呼び出し側は前の道
/// (PNG の連番)に戻す。
class RasqFrameEncoder {
  RasqFrameEncoder._(this._id, this.width, this.height);

  static const _channel = MethodChannel('io.rasq/frame_encoder');

  /// テストで差し替える(null = 端末の実装)。
  @visibleForTesting
  static RasqFrameEncoderBackend? backend;

  final int _id;
  final int width;
  final int height;
  int _frames = 0;
  bool _closed = false;

  /// 渡したフレームの数。
  int get frameCount => _frames;

  /// この端末で使えるか(Android / iOS / macOS)。
  static bool get platformSupported =>
      backend != null || (!kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.macOS));

  /// [path] に書き始める。幅と高さは偶数(H.264 の 4:2:0)。[bitrate] = bps。
  static Future<RasqFrameEncoder> start({required String path, required int width, required int height, required double fps, int bitrate = 12000000}) async {
    if (!platformSupported) throw UnsupportedError('frame encoder: not on this platform');
    if (width <= 0 || height <= 0 || width.isOdd || height.isOdd) throw ArgumentError('frame encoder: size must be even ($width x $height)');
    final args = {'path': path, 'width': width, 'height': height, 'fps': fps, 'bitrate': bitrate};
    final b = backend;
    final int id;
    try {
      id = b != null ? await b.start(args) : (await _channel.invokeMethod<int>('start', args))!;
    } on MissingPluginException {
      throw UnsupportedError('frame encoder: plugin missing');
    }
    return RasqFrameEncoder._(id, width, height);
  }

  /// 1 フレーム(RGBA、[width]×[height]×4 バイト)。順番に、前のフレームを待ってから渡すこと。
  Future<void> addFrame(Uint8List rgba) async {
    if (_closed) throw StateError('frame encoder: closed');
    if (rgba.length != width * height * 4) throw ArgumentError('frame encoder: ${rgba.length} bytes for $width x $height');
    final args = {'id': _id, 'rgba': rgba, 'index': _frames};
    final b = backend;
    if (b != null) {
      await b.frame(args);
    } else {
      await _channel.invokeMethod<void>('frame', args);
    }
    _frames++;
  }

  /// 書き終える(ファイルが閉じるまで待つ)。
  Future<void> finish() async {
    if (_closed) return;
    _closed = true;
    final b = backend;
    if (b != null) {
      await b.finish({'id': _id});
    } else {
      await _channel.invokeMethod<void>('finish', {'id': _id});
    }
  }

  /// やめる(途中のファイルは消す)。
  Future<void> cancel() async {
    if (_closed) return;
    _closed = true;
    try {
      final b = backend;
      if (b != null) {
        await b.cancel({'id': _id});
      } else {
        await _channel.invokeMethod<void>('cancel', {'id': _id});
      }
    } catch (_) {}
  }
}

/// テストの差し替え口。
abstract class RasqFrameEncoderBackend {
  Future<int> start(Map<String, Object?> args);
  Future<void> frame(Map<String, Object?> args);
  Future<void> finish(Map<String, Object?> args);
  Future<void> cancel(Map<String, Object?> args);
}
