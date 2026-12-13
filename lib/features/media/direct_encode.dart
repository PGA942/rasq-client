import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:rasq_frame_encoder/rasq_frame_encoder.dart';

import 'plusedit/plusedit_export.dart' show plusEditLog;

/// 書き出しの「直接の道」(D-918): Flutter が GPU で描いたフレームを生の RGBA で読み戻し、そのまま端末のハードウェア
/// エンコーダー([RasqFrameEncoder])へ流す。PNG への圧縮・一時ファイル・エンコーダー側での展開をしない。
///
/// 使えない(端末が非対応 / 大きさが奇数 / 途中で失敗)ときは [DirectEncodeFailure] を投げるか null を返すので、呼び出し側は
/// 前の道(PNG の連番 → StopMotion)でやり直す。
class DirectEncodeFailure implements Exception {
  const DirectEncodeFailure(this.cause);
  final Object cause;
  @override
  String toString() => 'DirectEncodeFailure($cause)';
}

/// 直接の道を使ってよいか(テストや調べもので切る)。
bool directEncodeEnabled = true;

/// 1 本ぶんの書き込み。描くのと書くのを重ねる(前のフレームの書き込みを待つのは、次のフレームを描いたあと)。
class DirectFrameSink {
  DirectFrameSink._(this._encoder);
  final RasqFrameEncoder _encoder;
  Future<void>? _pending;

  int get frameCount => _encoder.frameCount;

  /// [path] へ書き始める。使えなければ null(理由は記録へ)。
  static Future<DirectFrameSink?> open(String path, ui.Size size, double fps, {int bitrate = 12000000}) async {
    if (!directEncodeEnabled || !RasqFrameEncoder.platformSupported) return null;
    final w = size.width.round(), h = size.height.round();
    if (w.isOdd || h.isOdd) {
      plusEditLog('direct encode: odd size ${w}x$h, using PNG frames');
      return null;
    }
    try {
      return DirectFrameSink._(await RasqFrameEncoder.start(path: path, width: w, height: h, fps: fps, bitrate: bitrate));
    } catch (e) {
      plusEditLog('direct encode unavailable: $e');
      return null;
    }
  }

  /// 1 フレーム(描いた絵)。絵はここで捨てる。
  Future<void> add(ui.Image image) async {
    final Uint8List rgba;
    try {
      if (image.width != _encoder.width || image.height != _encoder.height) throw ArgumentError('frame ${image.width}x${image.height}');
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      rgba = data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } catch (e) {
      throw DirectEncodeFailure(e);
    } finally {
      image.dispose();
    }
    await _wait();
    _pending = _encoder.addFrame(rgba);
  }

  Future<void> _wait() async {
    final p = _pending;
    _pending = null;
    if (p == null) return;
    try {
      await p;
    } catch (e) {
      throw DirectEncodeFailure(e);
    }
  }

  /// 書き終える。
  Future<void> finish() async {
    await _wait();
    try {
      await _encoder.finish();
    } catch (e) {
      throw DirectEncodeFailure(e);
    }
  }

  Future<void> cancel() async {
    try {
      await _pending;
    } catch (_) {}
    await _encoder.cancel();
  }
}
