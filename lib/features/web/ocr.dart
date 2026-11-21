import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 画像の文字を**端末の中で**読む (D-640、契約 v0.27 rasq-sdk-sample docs/slots.md §2.16 `ocr.read`)。
///
/// - iOS / macOS = Apple Vision(`rasq/ocr` の `read`、`VNRecognizeTextRequest`)。画像も文字もどこにも送らず、保存しない。
/// - Android / Web / Linux / Windows はまだ読めない(`E01`)。Android の ML Kit は、ここで Android のビルドを確かめられないので後の回。
/// - 答えの `blocks` = `[{text, rect: {x, y, width, height}, confidence}]`(rect は画像の画素、左上が原点)、`engine` = `vision`。
@immutable
class OcrResult {
  const OcrResult({this.blocks = const [], this.engine = '', this.error});
  final List<Map<String, Object?>> blocks;
  final String engine;

  /// 読めなかったときのエラーコード(`E01` = この端末では読めない、`D01` = 画像が読めない、`F00` = 読み取りの失敗)。
  final String? error;
}

abstract interface class OcrBackend {
  Future<OcrResult> read(Uint8List image, {List<String> langs = const []});
}

class MethodChannelOcrBackend implements OcrBackend {
  const MethodChannelOcrBackend();
  static const _channel = MethodChannel('rasq/ocr');

  @override
  Future<OcrResult> read(Uint8List image, {List<String> langs = const []}) async {
    if (kIsWeb) return const OcrResult(error: 'E01');
    try {
      final r = await _channel.invokeMethod<Map<Object?, Object?>>('read', {'bytes': image, 'langs': langs.isEmpty ? const ['ja', 'en'] : langs});
      if (r == null) return const OcrResult(error: 'F00');
      if (r['error'] is String) return OcrResult(error: r['error'] as String);
      return OcrResult(
        engine: '${r['engine'] ?? 'vision'}',
        blocks: [
          for (final b in (r['blocks'] as List? ?? const []))
            if (b is Map) b.map((k, v) => MapEntry('$k', v is Map ? v.map((k2, v2) => MapEntry('$k2', v2)) : v)),
        ],
      );
    } on MissingPluginException {
      return const OcrResult(error: 'E01');
    } on PlatformException catch (e) {
      return OcrResult(error: e.code == 'D01' ? 'D01' : 'F00');
    }
  }
}

final ocrBackendProvider = Provider<OcrBackend>((ref) => const MethodChannelOcrBackend());
