import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:rasq_client/features/compose/poll_editor.dart';
import 'package:rasq_client/features/compose/poll_media/poll_media_codec.dart';
import 'package:rasq_client/features/compose/poll_media/poll_media_io.dart';

/// 投票の選択肢のメディアの印 (D-888): 正方形の画像の上端の 1 段に「どの投票の何番目か」を書き、縮めて再圧縮しても読み戻せる。
void main() {
  img.Image photo({int w = 1200, int h = 900, int seed = 1}) {
    final rnd = math.Random(seed);
    final im = img.Image(width: w, height: h, numChannels: 3);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final n = rnd.nextInt(30) - 15;
        final wave = (40 * math.sin(x / 29 + y / 17)).round();
        im.setPixelRgb(x, y, (80 + 140 * x / w + n + wave).clamp(0, 255), (150 + 50 * y / h + n).clamp(0, 255), (60 + n - wave).clamp(0, 255));
      }
    }
    return im;
  }

  Uint8List jpg(img.Image im) => Uint8List.fromList(img.encodeJpg(im, quality: 92));

  Uint8List served(Uint8List written, int side, int quality) {
    final im = img.decodeImage(written)!;
    final resized = side == im.width ? im : img.copyResize(im, width: side, height: side, interpolation: img.Interpolation.average);
    return Uint8List.fromList(img.encodeJpg(resized, quality: quality, chroma: img.JpegChroma.yuv420));
  }

  test('中身を詰めて戻す', () {
    final t = pollMediaUnpack(pollMediaPack(0xBEEF, 7))!;
    expect((t.pollId, t.choice), (0xBEEF, 7));
    expect(pollMediaUnpack([0xB1, 0, 0, 0]), isNull, reason: 'ヘッダーの印とは取り違えない');
  });

  test('書いて、縮めて再圧縮しても読める(960 / 498 / 200 px、JPEG 80 まで)', () {
    for (final (choice, seed) in [(0, 1), (3, 2), (9, 3)]) {
      final written = pollMediaWriteImage(PollMediaWriteJob(source: jpg(photo(seed: seed)), pollId: 0x1234, choice: choice))!;
      final im = img.decodeImage(written)!;
      expect((im.width, im.height), (pollMediaSide, pollMediaSide), reason: '真ん中で正方形に切る');
      for (final (side, q) in [(960, 92), (498, 80), (200, 80)]) {
        final tag = decodePollMediaBytes(served(written, side, q));
        expect(tag, isNotNull, reason: 'choice $choice / $side px / q$q');
        expect((tag!.pollId, tag.choice), (0x1234, choice));
      }
    }
  });

  test('ふつうの写真からは何も読まない', () {
    expect(decodePollMediaBytes(jpg(photo())), isNull);
    expect(decodePollMediaBytes(jpg(photo(w: 600, h: 600, seed: 4))), isNull);
  });

  test('ファイル名の印', () {
    final name = pollMediaFileName(0x00af, 2, 'clip.mp4');
    expect(name, 'rasqpoll-00af-2-clip.mp4');
    final t = pollMediaTagFromName(name)!;
    expect((t.pollId, t.choice), (0x00af, 2));
    expect(pollMediaTagFromName('clip.mp4'), isNull);
  });

  test('添付の印から選択肢 → 添付を組む(違う投票の印は少ないほうを捨てる、選択肢の外は捨てる)', () {
    final tags = {
      0: const PollMediaTag(pollId: 1, choice: 1),
      1: const PollMediaTag(pollId: 1, choice: 0),
      2: const PollMediaTag(pollId: 9, choice: 2),
      3: const PollMediaTag(pollId: 1, choice: 5),
    };
    expect(pollMediaAssign(tags, 3), {1: 0, 0: 1});
  });

  test('下書き: 空の選択肢を飛ばした番号で送り、名前にも印を書く', () async {
    final d = PollDraft(pollId: 0x0042);
    d.choices[0].text = 'A';
    d.addChoice();
    d.choices[2].text = 'C';
    final source = jpg(photo(w: 400, h: 300));
    d.media[2] = PollChoiceMedia(source: source, name: 'c.png', kind: PollMediaKind.image, mimeType: 'image/png');
    d.media[0] = PollChoiceMedia(source: Uint8List.fromList([1, 2, 3]), name: 'a.mp4', kind: PollMediaKind.video, mimeType: 'video/mp4');
    expect(d.isValid, isTrue);
    expect(d.sentIndexOf(2), 1);
    await d.prepareMedia();
    final files = d.attachments();
    expect(files.map((f) => f.$2), ['rasqpoll-0042-0-a.mp4', 'rasqpoll-0042-1-c.jpg']);
    expect(decodePollMediaBytes(files[1].$1)?.choice, 1);
    d.choices[2].clear();
    expect(d.isValid, isFalse, reason: 'メディアを付けた選択肢が空');
    d.dispose();
  });

  testWidgets('エディター: 「+」で付けると正方形と印の段が出る、押すと外せる', (tester) async {
    final d = PollDraft(pollId: 7);
    d.choices[0].text = 'A';
    d.choices[1].text = 'B';
    final media = PollChoiceMedia(source: Uint8List.fromList(img.encodePng(photo(w: 120, h: 120))), name: 'b.png', kind: PollMediaKind.image);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => PollEditor(
            draft: d,
            onRemove: () {},
            onPickMedia: (_, {required replacing}) async => media,
            onMediaMenu: (_) async => PollMediaAction.remove,
          ),
        ),
      ),
    ));
    await tester.tap(find.byKey(const ValueKey('composer.poll.media.add.1')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await tester.pump();
    expect(find.byKey(const ValueKey('composer.poll.media.1')), findsOneWidget);
    expect(find.byType(PollMediaBand), findsOneWidget);
    expect(d.mediaCount, 1);
    await tester.tap(find.byKey(const ValueKey('composer.poll.media.1')));
    await tester.pump();
    expect(d.mediaCount, 0);
    expect(find.byKey(const ValueKey('composer.poll.media.add.1')), findsOneWidget);
    d.dispose();
  });
}
