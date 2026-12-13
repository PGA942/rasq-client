import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:rasq_frame_encoder/rasq_frame_encoder.dart';

/// `media.render.*`(契約 v0.32、rasq-sdk-sample docs/host-functions.md)の 1 セッション = 1 本の動画 (D-923)。
///
/// プラグインがランタイムの中の GPU(wgpu)で描いたコマを、ワーカーから受けた順に端末のハードウェアエンコーダー
/// ([RasqFrameEncoder]: VideoToolbox / MediaCodec)へ流す。コマはプラグインの線形メモリを通らない。
///
/// - 受け取ったコマを全部書き終えたら(エンコーダーが追いついたら)[onNext] = call `media.render.next` で続きを促す
///   (ランタイムは 1 回 8 コマまでしか描かないので、待たずに積み上がることはない)。
/// - 終わり (`finish`) で動画を閉じて [onDone] に渡す。取り消し・失敗のときは `file` が null。
class MediaRenderJob {
  MediaRenderJob({required this.session, required this.spec, required this.path, required this.onNext, required this.onDone}) {
    final w = (spec['width'] as num?)?.toInt() ?? 0;
    final h = (spec['height'] as num?)?.toInt() ?? 0;
    final fps = (spec['fps'] as num?)?.toDouble() ?? 30;
    final bitrate = (spec['bitrate'] as num?)?.toInt() ?? defaultBitrate(w, h);
    _chain = RasqFrameEncoder.start(path: path, width: w, height: h, fps: fps, bitrate: bitrate).then((e) => _encoder = e, onError: _fail);
  }

  final int session;

  /// ランタイムが受け口に渡した `{session, width, height, fps, bitrate?, token?, name?}`。
  final Map<String, Object?> spec;
  final String path;

  /// 受け取ったコマを書き終えた(続きを描いてよい)。`frames` = 書いた合計。
  final void Function(int frames) onNext;

  /// 終わった。`file` = できた動画(取り消し・失敗は null)、`error` = 失敗の理由。
  final void Function({File? file, String? error, required int frames, required int durationMs}) onDone;

  String? get token => spec['token'] as String?;
  String get name => (spec['name'] as String?) ?? 'render.mp4';
  int get fps => (spec['fps'] as num?)?.toInt() ?? 30;

  RasqFrameEncoder? _encoder;
  late Future<void> _chain;
  int _queued = 0;
  int _written = 0;
  bool _ended = false;
  String? _error;

  int get framesWritten => _written;

  /// 大きさに見合うビットレート(1080p で 12 Mbps 前後、下限 2 Mbps)。
  static int defaultBitrate(int w, int h) => (w * h * 6).clamp(2000000, 40000000);

  void _fail(Object e) {
    _error ??= '$e';
  }

  void addFrame(Uint8List rgba) {
    if (_ended) return;
    _queued++;
    _chain = _chain.then((_) async {
      final enc = _encoder;
      if (_error != null || enc == null) return;
      try {
        await enc.addFrame(rgba);
        _written++;
      } catch (e) {
        _fail(e);
      }
    }).whenComplete(() {
      _queued--;
      if (_queued == 0 && !_ended) onNext(_written);
    });
  }

  /// 終わり(`cancel` = 取り消し)。書きかけのコマを待ってから閉じる。
  Future<void> end({required bool cancel}) {
    if (_ended) return _chain;
    _ended = true;
    return _chain = _chain.then((_) async {
      final enc = _encoder;
      final ms = fps <= 0 ? 0 : _written * 1000 ~/ fps;
      if (cancel || _error != null || enc == null || _written == 0) {
        try {
          await enc?.cancel();
        } catch (_) {}
        _deleteQuietly();
        onDone(error: cancel ? null : (_error ?? 'no frames'), frames: _written, durationMs: ms);
        return;
      }
      try {
        await enc.finish();
        onDone(file: File(path), frames: _written, durationMs: ms);
      } catch (e) {
        _deleteQuietly();
        onDone(error: '$e', frames: _written, durationMs: ms);
      }
    });
  }

  void _deleteQuietly() {
    try {
      final f = File(path);
      if (f.existsSync()) f.deleteSync();
    } catch (_) {}
  }
}
