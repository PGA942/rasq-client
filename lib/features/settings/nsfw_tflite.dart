import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:tflite_flutter/tflite_flutter.dart';

import '../emoji/emoji_image_decode.dart';
import '../theme/icon_theme/bounded_image.dart';
import 'nsfw_check.dart';

/// 画像の自動の閲覧注意の判定器 (D-699): GantMan/nsfw_model 1.2.0 の MobileNet V2(1.4、224×224)の TFLite
/// (`assets/models/nsfw_mobilenet_v2_140_224.tflite`、MIT、`assets/models/nsfw_model_LICENSE.txt`)。
///
/// - 入力 [1,224,224,3] の float32(RGB を 0〜1 に)、出力 [1,5] = drawings / hentai / neutral / porn / sexy の確率。
/// - 閲覧注意らしさ = hentai + porn + sexy([nsfwScoreOf])。
/// - 端末の中だけで判定する(画像はサムネイルをこの端末が取りに行くだけで、どこへも送らない)。推論は別の isolate。
/// - 端末 (iOS / Android) だけ。Web は [NoNsfwClassifier] のまま(device_overrides_web)。
class TfliteNsfwClassifier extends NsfwClassifier {
  TfliteNsfwClassifier({Future<Uint8List?> Function(Uri)? fetch}) : _fetch = fetch ?? ((u) => fetchBounded(u, maxBytes: maxImageBytes));

  static const asset = 'assets/models/nsfw_mobilenet_v2_140_224.tflite';
  static const size = 224;
  static const maxImageBytes = 8 * 1024 * 1024;

  final Future<Uint8List?> Function(Uri) _fetch;
  Future<(Interpreter, IsolateInterpreter)?>? _loading;
  bool _failed = false;

  @override
  bool get available => !_failed;

  Future<(Interpreter, IsolateInterpreter)?> _load() => _loading ??= () async {
        try {
          final model = await rootBundle.load(asset);
          final interpreter = Interpreter.fromBuffer(model.buffer.asUint8List(model.offsetInBytes, model.lengthInBytes), options: InterpreterOptions()..threads = 2);
          final input = interpreter.getInputTensor(0).shape;
          final output = interpreter.getOutputTensor(0).shape;
          if (!listEquals(input, const [1, size, size, 3]) || !listEquals(output, const [1, 5])) {
            interpreter.close();
            throw StateError('nsfw model: unexpected shapes $input → $output');
          }
          return (interpreter, await IsolateInterpreter.create(address: interpreter.address));
        } catch (e) {
          debugPrint('nsfw: load failed: $e');
          _failed = true;
          return null;
        }
      }();

  @override
  Future<double?> score(Uri image) async {
    final bytes = await _fetch(image);
    if (bytes == null) return null;
    final rgba = await decodeEmojiRgba(bytes, size: size);
    if (rgba == null) return null;
    final loaded = await _load();
    if (loaded == null) return null;
    final out = Float32List(5);
    await loaded.$2.run(nsfwInputOf(rgba).buffer, out.buffer);
    return nsfwScoreOf(out);
  }
}

/// RGBA(224×224)→ 入力の float32(RGB、0〜1)。
@visibleForTesting
Float32List nsfwInputOf(Uint8List rgba) {
  final n = rgba.length ~/ 4;
  final out = Float32List(n * 3);
  for (var i = 0; i < n; i++) {
    out[i * 3] = rgba[i * 4] / 255;
    out[i * 3 + 1] = rgba[i * 4 + 1] / 255;
    out[i * 3 + 2] = rgba[i * 4 + 2] / 255;
  }
  return out;
}

/// 出力(drawings, hentai, neutral, porn, sexy)→ 閲覧注意らしさ。
@visibleForTesting
double nsfwScoreOf(List<double> p) => p.length < 5 ? 0 : (p[1] + p[3] + p[4]).clamp(0, 1).toDouble();
