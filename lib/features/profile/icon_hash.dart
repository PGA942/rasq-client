import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;

import '../theme/icon_theme/bounded_image.dart' show decodeBounded, fetchBounded;

/// アイコンの ImageHash (D-789): 差分ハッシュ(dHash、64 ビット)。アイコンの長押しのプレビューで、**別のサービスなのに
/// 見分けにくいアイコン**(Mastodon の既定のアイコンを使うサーバーどうしなど)を見つけ、そのときだけサービスの名前を出す。
///
/// 9×8 の灰色に縮め、横に隣り合う画素の明るさの大小を 64 ビットにする。Web の int は 53 ビットなので 8 バイトで持つ。
Uint8List dHash(img.Image image) {
  final small = img.copyResize(img.grayscale(image.convert(numChannels: 4)), width: 9, height: 8, interpolation: img.Interpolation.average);
  final out = Uint8List(8);
  for (var y = 0; y < 8; y++) {
    var byte = 0;
    for (var x = 0; x < 8; x++) {
      // 透明な所は白とみなす(アイコンの背景の透け方で値が変わらないように)。
      double lum(int px) {
        final p = small.getPixel(px, y);
        final a = p.a / p.maxChannelValue;
        return p.r / p.maxChannelValue * a + (1 - a);
      }

      if (lum(x) > lum(x + 1)) byte |= 1 << x;
    }
    out[y] = byte;
  }
  return out;
}

/// 2 つのハッシュの違うビットの数(0〜64)。
int hashDistance(Uint8List a, Uint8List b) {
  var n = 0;
  for (var i = 0; i < 8; i++) {
    var v = a[i] ^ b[i];
    while (v != 0) {
      n += v & 1;
      v >>= 1;
    }
  }
  return n;
}

/// 「似ている」とみなす違いの上限(64 ビット中)。同じ絵の縮小・再圧縮・余白の違い程度は 10 以内に収まる。
const iconHashSimilarDistance = 10;

/// [url] のアイコンの dHash。読めない(上限超え・SVG / ICO など復号できない形式)なら null。
final iconHashProvider = FutureProvider.family<Uint8List?, Uri>((ref, url) async {
  final bytes = await fetchBounded(url, maxBytes: 1024 * 1024, timeout: const Duration(seconds: 6));
  if (bytes == null) return null;
  return compute(_hashBytes, bytes);
});

Uint8List? _hashBytes(Uint8List bytes) {
  final image = decodeBounded(bytes, maxWidth: 2048, maxHeight: 2048);
  return image == null ? null : dHash(image);
}
