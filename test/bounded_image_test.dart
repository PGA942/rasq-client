import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:rasq_client/features/profile/header_hint/header_hint_reader.dart';
import 'package:rasq_client/features/theme/icon_theme/bounded_image.dart';
import 'package:rasq_client/features/theme/icon_theme/icon_theme_reader.dart';

/// D-594(Codex Security 2026-11-18 #4 #5): 外から取る画像は、受けながら数えて切り、復号の前に寸法を見る。
void main() {
  final url = Uri.parse('https://cdn.test/a.png');

  group('fetchBounded', () {
    MockClient streaming(List<List<int>> chunks, {int status = 200, int? length, void Function()? onRead}) =>
        MockClient.streaming((req, _) async {
          final controller = StreamController<List<int>>();
          () async {
            for (final c in chunks) {
              if (controller.isClosed) return;
              onRead?.call();
              controller.add(c);
              await Future<void>.delayed(Duration.zero);
            }
            await controller.close();
          }();
          return http.StreamedResponse(controller.stream, status, contentLength: length);
        });

    test('上限までは全部受ける', () async {
      final got = await fetchBounded(url, maxBytes: 10, client: streaming([[1, 2, 3], [4, 5]]));
      expect(got, [1, 2, 3, 4, 5]);
    });

    test('長さの分からない応答も、上限を超えた時点で切る(残りは読まない)', () async {
      var reads = 0;
      final big = List.filled(1024, 7);
      final got = await fetchBounded(url, maxBytes: 3000, client: streaming(List.filled(100, big), onRead: () => reads++));
      expect(got, isNull);
      expect(reads, lessThan(10), reason: '2 MiB 相当を超えたら止める(100 塊を全部は読まない)');
    });

    test('Content-Length が上限より大きければ、読まずに断る。200 以外も null', () async {
      expect(await fetchBounded(url, maxBytes: 10, client: streaming([[1]], length: 11)), isNull);
      expect(await fetchBounded(url, maxBytes: 10, client: streaming([[1]], status: 404)), isNull);
      expect(await fetchBounded(Uri.parse('file:///etc/passwd'), maxBytes: 10, client: streaming([[1]])), isNull);
    });
  });

  group('decodeBounded', () {
    Uint8List png(int w, int h) => img.encodePng(img.Image(width: w, height: h));

    /// PNG の IHDR の寸法だけを書き換える(中身は小さいまま。CRC も合わせる)。
    Uint8List withDeclaredSize(Uint8List bytes, int w, int h) {
      final b = Uint8List.fromList(bytes);
      final d = ByteData.sublistView(b);
      // 8 バイトの印の後: 長さ(4) 'IHDR'(4) 幅(4) 高さ(4) …(5) CRC(4)。
      d.setUint32(16, w);
      d.setUint32(20, h);
      d.setUint32(29, _crc32(b.sublist(12, 29)));
      return b;
    }

    test('上限の内なら先頭のフレームを復号する', () {
      final im = decodeBounded(png(64, 64), maxWidth: 100, maxHeight: 100);
      expect(im?.width, 64);
    });

    test('小さな圧縮画像でも、巨大な寸法を名乗るものは画素を確保する前に断る', () {
      final evil = withDeclaredSize(png(64, 64), 60000, 60000); // 復号すれば 14 GB 余りの RGBA
      expect(evil.length, lessThan(2000));
      final sw = Stopwatch()..start();
      expect(decodeBounded(evil, maxWidth: maxIconSide, maxHeight: maxIconSide), isNull);
      expect(sw.elapsedMilliseconds, lessThan(1000));
      expect(decodeIconThemeBytes(evil), isNull);
      expect(decodeHeaderHintBytes(withDeclaredSize(png(300, 100), 30000, 10000)), isNull);
    });

    test('知らない形式・壊れたものは null', () {
      expect(decodeBounded(Uint8List.fromList([1, 2, 3]), maxWidth: 10, maxHeight: 10), isNull);
      final broken = png(64, 64).sublist(0, 40);
      expect(decodeBounded(broken, maxWidth: 100, maxHeight: 100), isNull);
    });
  });

  group('復号の前に寸法を読める形式だけ (D-643)', () {
    for (final (name, encode) in [('png', img.encodePng), ('jpeg', img.encodeJpg), ('gif', img.encodeGif), ('webp', img.encodeWebP)]) {
      test('$name は読める', () {
        final got = decodeBounded(encode(img.Image(width: 64, height: 48)), maxWidth: 100, maxHeight: 100);
        expect((got?.width, got?.height), (64, 48));
      });
    }

    for (final (name, encode) in [('bmp', img.encodeBmp), ('tiff', img.encodeTiff), ('tga', img.encodeTga), ('ico', img.encodeIco)]) {
      test('$name は小さくても読まない', () {
        expect(decodeBounded(encode(img.Image(width: 16, height: 16)), maxWidth: 100, maxHeight: 100), isNull);
      });
    }

    test('OpenEXR: 寸法だけを聞いても画素用のメモリが確保されるので、形式ごと読まない', () {
      final bytes = _exr(1024, 1024);
      expect(bytes.length, lessThan(64 * 1024));
      // ライブラリの振る舞い: `startDecode`(復号の前の段)だけで画素の置き場が出来ている。
      final decoder = img.ExrDecoder()..startDecode(bytes);
      expect(decoder.exrImage!.getPart(0).framebuffer!.lengthInBytes, greaterThanOrEqualTo(6000000));
      expect(decodeBounded(bytes, maxWidth: maxIconSide, maxHeight: maxIconSide), isNull);
    });

    test('JPEG: 寸法の確認より先にブロックを確保しない', () {
      final evil = _jpegDeclaring(img.encodeJpg(img.Image(width: 16, height: 16)), 5000, 5000);
      expect(_growth(() => expect(decodeBounded(evil, maxWidth: maxIconSide, maxHeight: maxIconSide), isNull)), lessThan(_allowedGrowth));
    });

    test('PNG: 寸法に合わない量へ展開される中身は、展開し切る前に断る', () {
      final evil = _pngInflatingTo(64, 64, 256); // 名乗りは 64×64、展開すると 256 MB
      expect(evil.length, lessThan(2 * 1024 * 1024));
      expect(_growth(() => expect(decodeBounded(evil, maxWidth: maxIconSide, maxHeight: maxIconSide), isNull)), lessThan(_allowedGrowth));
    });

    test('JPEG: EXIF の向きは保ち、ほかの EXIF は読まない', () {
      final im = img.Image(width: 64, height: 32);
      final turned = _withExif(img.encodeJpg(im), _exifOrientation(6));
      final got = decodeBounded(turned, maxWidth: 100, maxHeight: 100);
      expect((got?.width, got?.height), (32, 64));
    });
  });
}

const _allowedGrowth = 64 * 1024 * 1024;

/// [body] の間に増えたメモリ。
int _growth(void Function() body) {
  final now = ProcessInfo.currentRss, peak = ProcessInfo.maxRss;
  body();
  final a = ProcessInfo.currentRss - now, b = ProcessInfo.maxRss - peak;
  return a > b ? a : b;
}

/// RGB half float・ZIP の OpenEXR(中身の画素は持たない)。
Uint8List _exr(int w, int h) {
  final b = BytesBuilder();
  List<int> i32(int v) => (ByteData(4)..setInt32(0, v, Endian.little)).buffer.asUint8List();
  void attr(String name, String type, List<int> value) => b
    ..add([...ascii.encode(name), 0, ...ascii.encode(type), 0, ...i32(value.length), ...value]);
  b.add([0x76, 0x2F, 0x31, 0x01, 2, 0, 0, 0]);
  attr('channels', 'chlist', [
    for (final c in 'BGR'.codeUnits) ...[c, 0, ...i32(1), 0, 0, 0, 0, ...i32(1), ...i32(1)],
    0,
  ]);
  attr('compression', 'compression', [3]); // ZIP
  attr('dataWindow', 'box2i', [...i32(0), ...i32(0), ...i32(w - 1), ...i32(h - 1)]);
  attr('displayWindow', 'box2i', [...i32(0), ...i32(0), ...i32(w - 1), ...i32(h - 1)]);
  attr('lineOrder', 'lineOrder', [0]);
  attr('pixelAspectRatio', 'float', [0, 0, 0x80, 0x3F]);
  attr('screenWindowCenter', 'v2f', List.filled(8, 0));
  attr('screenWindowWidth', 'float', [0, 0, 0x80, 0x3F]);
  b.addByte(0);
  // 走査線の塊(16 行ずつ): 位置の表、それから (y, 長さ, 0 を zlib で詰めたもの)。
  final blocks = (h + 15) ~/ 16;
  var at = b.length + blocks * 8;
  final chunks = BytesBuilder();
  for (var y = 0; y < h; y += 16) {
    final lines = h - y < 16 ? h - y : 16;
    final packed = zlib.encode(Uint8List(w * 6 * lines));
    b.add((ByteData(8)..setUint32(0, at, Endian.little)).buffer.asUint8List());
    chunks.add([...i32(y), ...i32(packed.length), ...packed]);
    at += 8 + packed.length;
  }
  b.add(chunks.toBytes());
  return b.toBytes();
}

/// JPEG の SOF の寸法だけを書き換える。
Uint8List _jpegDeclaring(Uint8List bytes, int w, int h) {
  final b = Uint8List.fromList(bytes);
  for (var i = 2; i + 8 < b.length; i++) {
    if (b[i] == 0xFF && b[i + 1] >= 0xC0 && b[i + 1] <= 0xC2) {
      ByteData.sublistView(b)
        ..setUint16(i + 5, h)
        ..setUint16(i + 7, w);
      return b;
    }
  }
  throw StateError('no SOF');
}

Uint8List _pngInflatingTo(int w, int h, int mib) {
  final packed = BytesBuilder();
  final sink = ZLibCodec().encoder.startChunkedConversion(ByteConversionSink.withCallback(packed.add));
  final zeros = Uint8List(1 << 20);
  for (var i = 0; i < mib; i++) {
    sink.add(zeros);
  }
  sink.close();
  List<int> u32(int v) => (ByteData(4)..setUint32(0, v)).buffer.asUint8List();
  List<int> chunk(String type, List<int> data) {
    final body = [...ascii.encode(type), ...data];
    return [...u32(data.length), ...body, ...u32(_crc32(body))];
  }

  return Uint8List.fromList([
    137, 80, 78, 71, 13, 10, 26, 10,
    ...chunk('IHDR', [...u32(w), ...u32(h), 8, 6, 0, 0, 0]),
    ...chunk('IDAT', packed.toBytes()),
    ...chunk('IEND', []),
  ]);
}

List<int> _exifOrientation(int o) => [0x4D, 0x4D, 0, 42, 0, 0, 0, 8, 0, 1, 0x01, 0x12, 0, 3, 0, 0, 0, 1, 0, o, 0, 0, 0, 0, 0, 0];

Uint8List _withExif(Uint8List jpeg, List<int> tiff) {
  final n = 2 + 6 + tiff.length;
  return Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE1, n >> 8, n & 0xFF, 0x45, 0x78, 0x69, 0x66, 0, 0, ...tiff, ...jpeg.sublist(2)]);
}

int _crc32(List<int> data) {
  var crc = 0xFFFFFFFF;
  for (final b in data) {
    crc ^= b;
    for (var k = 0; k < 8; k++) {
      crc = (crc & 1) != 0 ? (crc >> 1) ^ 0xEDB88320 : crc >> 1;
    }
  }
  return crc ^ 0xFFFFFFFF;
}
