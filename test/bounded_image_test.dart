import 'dart:async';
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
