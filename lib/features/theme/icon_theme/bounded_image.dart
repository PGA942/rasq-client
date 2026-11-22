import 'dart:async';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;

import 'image_gate.dart';

/// 外から取る画像の上限 (D-594、Codex Security 2026-11-18 #4 #5)。アイコンのテーマとヘッダーの手がかりで使う。
///
/// - 取る: 応答を全部受け取ってから大きさを見るのではなく、受けながら数え、[maxBytes] を超えた時点で切る
///   (`Content-Length` が大きければ読まずに断る。長さの分からない応答も同じ上限)。
/// - 復号: 小さな圧縮画像でも、元の解像度で RGBA に広げるとメモリを使い切り得る。画像ライブラリへ渡す前に [gateImage] が
///   形式(PNG・JPEG・GIF・WebP だけ)と寸法と展開量を確かめる (D-643)。動く画像は先頭のフレームだけを復号する。

/// [url] を [maxBytes] まで取る。200 以外・上限超え・時間切れ・通信の失敗は null。
Future<Uint8List?> fetchBounded(Uri url, {required int maxBytes, http.Client? client, Duration timeout = const Duration(seconds: 15)}) async {
  if (url.scheme != 'https' && url.scheme != 'http') return null;
  final c = client ?? http.Client();
  try {
    final res = await c.send(http.Request('GET', url)).timeout(timeout);
    if (res.statusCode != 200) {
      unawaited(res.stream.listen(null).cancel());
      return null;
    }
    final declared = res.contentLength;
    if (declared != null && declared > maxBytes) {
      unawaited(res.stream.listen(null).cancel());
      return null;
    }
    final out = BytesBuilder(copy: false);
    final done = Completer<Uint8List?>();
    late final StreamSubscription<List<int>> sub;
    sub = res.stream.listen(
      (chunk) {
        if (out.length + chunk.length > maxBytes) {
          unawaited(sub.cancel());
          if (!done.isCompleted) done.complete(null);
          return;
        }
        out.add(chunk);
      },
      onError: (Object _) {
        if (!done.isCompleted) done.complete(null);
      },
      onDone: () {
        if (!done.isCompleted) done.complete(out.takeBytes());
      },
      cancelOnError: true,
    );
    return await done.future.timeout(timeout, onTimeout: () {
      unawaited(sub.cancel());
      return null;
    });
  } catch (_) {
    return null; // 通信の失敗・時間切れ
  } finally {
    if (client == null) c.close();
  }
}

/// [bytes] の形式と寸法を復号の前に確かめ、[maxWidth] × [maxHeight] に収まるときだけ先頭のフレームを復号する。
/// PNG・JPEG・GIF・WebP 以外(OpenEXR・TIFF・BMP など)・壊れたもの・上限超えは null (D-643)。
img.Image? decodeBounded(Uint8List bytes, {required int maxWidth, required int maxHeight}) {
  try {
    final gated = gateImage(bytes, maxWidth: maxWidth, maxHeight: maxHeight);
    if (gated == null) return null;
    final decoder = switch (gated.format) {
      GatedFormat.png => img.PngDecoder(),
      GatedFormat.jpeg => img.JpegDecoder(),
      GatedFormat.gif => img.GifDecoder(),
      GatedFormat.webp => img.WebPDecoder(),
    };
    final frame = decoder.decode(gated.bytes, frame: 0);
    if (frame == null) return null;
    // JPEG は EXIF の向きで縦横が入れ替わる。
    if (frame.width > maxWidth || frame.height > maxHeight) return null;
    return frame;
  } catch (_) {
    return null; // 壊れた / 知らない形式
  }
}
