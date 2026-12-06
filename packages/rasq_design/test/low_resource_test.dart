import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';

/// 2x2・2 コマの GIF。
final _gif = base64Decode('R0lGODlhAgACAIEAAP8AAAAAAAAAAAAAACH/C05FVFNDQVBFMi4wAwEAAAAh+QQABQAAACwAAAAAAgACAAAIBgABCAQQEAAh+QQBBQABACwAAAAAAgACAIEAAP8AAAAAAAAAAAAIBgABCAQQEAA7');

/// 中身のデコードが返した codec を覚えておく画像。
class _Probe extends ImageProvider<_Probe> {
  _Probe(this.bytes);
  final Uint8List bytes;
  ui.Codec? codec;

  @override
  Future<_Probe> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_Probe key, ImageDecoderCallback decode) => OneFrameImageStreamCompleter(() async {
        final c = codec = await decode(await ui.ImmutableBuffer.fromUint8List(bytes));
        return ImageInfo(image: (await c.getNextFrame()).image);
      }());
}

/// 低リソースモード (rasq-client D-827)。
void main() {
  test('RasqStillImage: 動く絵を 1 コマだけの codec にして渡す。キャッシュの鍵は動く版と別', () async {
    final plain = _Probe(_gif), still = _Probe(_gif);
    final infos = <ImageInfo>[];
    await Future.wait([
      for (final p in <ImageProvider>[plain, RasqStillImage(still)])
        () {
          final done = Completer<void>();
          p.resolve(ImageConfiguration.empty).addListener(ImageStreamListener((info, _) {
            infos.add(info);
            if (!done.isCompleted) done.complete();
          }));
          return done.future;
        }(),
    ]);
    expect(plain.codec!.frameCount, 2);
    expect(still.codec!.frameCount, 1);
    expect(still.codec!.repetitionCount, 0);
    expect(await RasqStillImage(plain).obtainKey(ImageConfiguration.empty), isNot(plain));
    expect(RasqStillImage(plain), RasqStillImage(plain));
    for (final i in infos) {
      i.dispose();
    }
  });

  group('rasqMediaImage', () {
    final url = Uri.parse('https://cdn.example/a.gif');
    Future<ImageProvider> provider(WidgetTester tester, {required bool low}) async {
      late ImageProvider got;
      await tester.pumpWidget(RasqLowResourceScope(
        enabled: low,
        child: Builder(builder: (context) {
          got = rasqMediaImage(context, url, decodeHeight: 20);
          return const SizedBox();
        }),
      ));
      return got;
    }

    testWidgets('ふだんは表示の大きさで縮めるだけ。低リソースモードは 1 コマだけの包みも掛ける', (tester) async {
      expect(await provider(tester, low: false), isA<ResizeImage>());
      final low = await provider(tester, low: true);
      expect(low, isA<RasqStillImage>());
      expect((low as RasqStillImage).image, isA<ResizeImage>());
    });

    testWidgets('包みが無ければ切', (tester) async {
      late bool got;
      await tester.pumpWidget(Builder(builder: (context) {
        got = RasqLowResourceScope.of(context);
        return const SizedBox();
      }));
      expect(got, isFalse);
    });
  });

  group('rasqMediaCoverWidth', () {
    const tile = BoxConstraints.tightFor(width: 300, height: 200);
    MediaItem item({int? w, int? h}) => MediaItem(id: 'm', type: MediaType.image, url: Uri.parse('https://cdn.example/a.jpg'), width: w, height: h);

    test('ふだんはタイルの幅の 2 倍 (D-550)', () {
      expect(rasqMediaCoverWidth(item(w: 1600, h: 1200), tile, low: false), 600);
    });

    test('低リソースモードで絵の大きさが分かれば、覆うのにちょうどの幅', () {
      // 4:3 の絵を 3:2 のタイルに: 幅で決まる。
      expect(rasqMediaCoverWidth(item(w: 1600, h: 1200), tile, low: true), closeTo(300, 0.001));
      // 16:9 の絵: 高さ 200 に合わせると幅は 355.6。
      expect(rasqMediaCoverWidth(item(w: 1600, h: 900), tile, low: true), closeTo(355.56, 0.01));
    });

    test('絵の大きさが分からなければ、ふだんと同じ', () {
      expect(rasqMediaCoverWidth(item(), tile, low: true), 600);
      expect(rasqMediaCoverWidth(item(w: 10, h: 10), const BoxConstraints(maxWidth: double.infinity), low: true), isNull);
    });
  });
}
