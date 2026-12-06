import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:rasq_client/backend/limited_http.dart';
import 'package:rasq_client/features/compose/post_video.dart' show isAudioMedia;
import 'package:rasq_client/features/media/audio_bar.dart';
import 'package:rasq_client/features/media/csv_view.dart';
import 'package:rasq_client/features/media/file_viewer_hooks.dart';
import 'package:rasq_client/features/media/pdf_view.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';

/// ファイルの表示 (D-841〜D-844): 種類の判定・CSV の文字コード / 区切り / 表・音声の再生バー・PDF のページ送り。
void main() {
  MediaItem file(String name, {String? mime, String id = 'f'}) => MediaItem(id: id, type: MediaType.file, url: Uri.parse('https://example.test/files/$id'), fileName: name, mimeType: mime);

  group('種類の判定 (D-841)', () {
    test('MIME タイプを先に、無ければ拡張子で', () {
      expect(file('a.csv').fileKind, MediaFileKind.csv);
      expect(file('a.TSV').fileKind, MediaFileKind.csv);
      expect(file('a.pdf').fileKind, MediaFileKind.pdf);
      expect(file('a.m4a').fileKind, MediaFileKind.audio);
      expect(file('a.zip').fileKind, MediaFileKind.other);
      expect(file('音声', mime: 'audio/mpeg').fileKind, MediaFileKind.audio);
      expect(file('data', mime: 'text/csv; charset=utf-8').fileKind, MediaFileKind.csv);
      expect(file('doc', mime: 'application/pdf').fileKind, MediaFileKind.pdf);
      // 画像 / 動画はファイルではない。
      expect(MediaItem(id: 'i', type: MediaType.image, url: Uri.parse('https://example.test/a.pdf')).fileKind, MediaFileKind.other);
      // 音声の判定は 1 か所 (isAudioMedia も同じ答え)。
      expect(isAudioMedia(file('音声', mime: 'audio/*')), isTrue);
      expect(isAudioMedia(file('a.csv')), isFalse);
    });

    test('mimeType は JSON を行き来する', () {
      final m = file('a.csv', mime: 'text/csv');
      expect(SnsWire.mediaFrom(SnsWire.media(m)).mimeType, 'text/csv');
    });
  });

  group('CSV の文字コード (D-843)', () {
    test('UTF-8(BOM あり / なし)', () {
      final (a, ea) = decodeCsvBytes(Uint8List.fromList(utf8.encode('名前,値\n')));
      expect((a, ea), ('名前,値\n', CsvEncoding.utf8));
      final (b, eb) = decodeCsvBytes(Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode('a,b')]));
      expect((b, eb), ('a,b', CsvEncoding.utf8));
    });

    test('Shift_JIS(CP932): UTF-8 として読めなければ。NEC 特殊文字・半角カナも', () {
      // 名前,値 / ①番,髙橋 / ｱｲｳ,〜テスト(Python の cp932 で書いたもの)
      final bytes = Uint8List.fromList([
        0x96, 0xBC, 0x91, 0x4F, 0x2C, 0x92, 0x6C, 0x0A, 0x87, 0x40, 0x94, 0xD4, 0x2C, 0xEE, 0xE0, 0x8B, 0xB4, 0x0A, //
        0xB1, 0xB2, 0xB3, 0x2C, 0x81, 0x60, 0x83, 0x65, 0x83, 0x58, 0x83, 0x67, 0x0A,
      ]);
      final (text, enc) = decodeCsvBytes(bytes);
      expect(enc, CsvEncoding.shiftJis);
      final lines = text.split('\n');
      expect(lines[0], '名前,値');
      // 髙(NEC 選定 IBM 拡張)は表に無いので �、区切りはずれない。
      expect(lines[1], '①番,�橋');
      expect(lines[2], 'ｱｲｳ,～テスト');
    });

    test('Shift_JIS の IBM 拡張(0xFA〜)は 2 バイトで 1 字の �、後ろが化けない', () {
      expect(decodeShiftJis(Uint8List.fromList([0xFA, 0x40, 0x2C, 0x78, 0x0A])), '�,x\n');
      // 最後に先頭バイトだけ残っていたら捨てる。
      expect(decodeShiftJis(Uint8List.fromList([0x61, 0x82])), 'a');
    });

    test('UTF-16LE(BOM)', () {
      final units = 'a\tb\n'.codeUnits;
      final bytes = Uint8List.fromList([0xFF, 0xFE, for (final u in units) ...[u & 0xFF, u >> 8]]);
      expect(decodeCsvBytes(bytes), ('a\tb\n', CsvEncoding.utf16le));
    });

    test('途中で切ったときは最後の改行より後ろを捨てる(字の途中で切らない)', () {
      final full = utf8.encode('名前,値\n日本,語');
      final cut = Uint8List.fromList(full.sublist(0, full.length - 1)); // 「語」の途中
      expect(decodeCsvBytes(cut, truncated: true).$1, '名前,値\n');
    });
  });

  group('CSV の区切りと読み方 (D-843)', () {
    test('カンマ / タブを行ごとの数で決める。引用符の中は数えない', () {
      expect(detectCsvDelimiter('a,b,c\n1,2,3\n'), ',');
      expect(detectCsvDelimiter('a\tb\tc\n1\t2\t3\n'), '\t');
      expect(detectCsvDelimiter('"x,y"\tb\n"1,2"\t3\n'), '\t');
      expect(detectCsvDelimiter('a,b\n', extension: 'tsv'), '\t');
      expect(detectCsvDelimiter('only\n'), ',');
    });

    test('引用符・"" ・引用符の中の改行・CRLF・空の行', () {
      final r = parseCsv('名前,メモ\r\n"山田, 太郎","1行目\n2行目"\r\n\r\n"say ""hi""",\n', ',');
      expect(r.truncated, isFalse);
      expect(r.rows, [
        ['名前', 'メモ'],
        ['山田, 太郎', '1行目\n2行目'],
        ['say "hi"', ''],
      ]);
    });

    test('先頭 N 行で止め、続きがあれば truncated', () {
      final text = List.generate(10, (i) => '$i,x').join('\n');
      final r = parseCsv(text, ',', maxRows: 4);
      expect(r.rows.length, 4);
      expect(r.truncated, isTrue);
      expect(parseCsv('a\nb\n', ',', maxRows: 2).truncated, isFalse);
      final t = parseCsvBytes(Uint8List.fromList(utf8.encode(text)), maxRows: 4);
      expect((t.rows.length, t.truncated, t.delimiter), (4, true, ','));
    });
  });

  group('先頭だけ読む GET (D-843)', () {
    test('上限で読むのをやめ、truncated で返す / 短ければそのまま', () async {
      final big = List<int>.generate(10000, (i) => i % 256);
      final client = _StreamClient(big, chunk: 1000);
      final head = await getLimitedHead(Uri.parse('https://example.test/a.csv'), maxBytes: 2500, timeout: const Duration(seconds: 5), client: client);
      expect(head.truncated, isTrue);
      expect(head.response.statusCode, 200);
      expect(head.response.bodyBytes, big.sublist(0, 2500));
      final small = await getLimitedHead(Uri.parse('https://example.test/a.csv'), maxBytes: 20000, timeout: const Duration(seconds: 5), client: _StreamClient(big, chunk: 1000));
      expect((small.truncated, small.response.bodyBytes.length), (false, 10000));
    });
  });

  Widget host(Widget child) => MaterialApp(home: Scaffold(body: SizedBox(width: 400, height: 600, child: child)));

  group('CSV の表 (D-843)', () {
    testWidgets('見出し・情報・仮想スクロール(見えない行は作らない)・先頭だけの注意', (tester) async {
      final rows = [
        ['名前', '値'],
        for (var i = 1; i <= 5000; i++) ['行$i', '$i'],
      ];
      await tester.pumpWidget(host(CsvTableView(table: CsvTable(rows: rows, encoding: CsvEncoding.shiftJis, delimiter: '\t', truncated: true))));
      expect(find.byKey(const ValueKey('csv.head')), findsOneWidget);
      expect(find.text('名前'), findsOneWidget);
      expect(find.text('行1'), findsOneWidget);
      expect(find.text('行4000'), findsNothing); // 仮想スクロール
      final info = tester.widget<Text>(find.byKey(const ValueKey('csv.info'))).data!;
      expect(info, contains('Shift_JIS'));
      expect(find.byKey(const ValueKey('csv.truncated')), findsOneWidget);
      // 下へスクロールしても見出しは留まる。
      await tester.drag(find.byKey(const ValueKey('csv.rows')), const Offset(0, -3000));
      await tester.pump();
      expect(find.text('名前'), findsOneWidget);
      expect(find.text('行1'), findsNothing);
    });

    testWidgets('読み込み中 → 表。失敗はやり直しできる', (tester) async {
      var calls = 0;
      final done = Completer<CsvTable>();
      Future<CsvTable> loader(MediaItem item, {bool Function()? cancelled}) {
        calls++;
        if (calls == 1) return Future.error(Exception('boom'));
        return done.future;
      }

      await tester.pumpWidget(host(CsvFileView(item: file('a.csv'), loader: loader)));
      await tester.pump();
      expect(find.byKey(const ValueKey('csv.error')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('file.retry')));
      await tester.pump();
      expect(find.byKey(const ValueKey('csv.loading')), findsOneWidget);
      done.complete(parseCsvBytes(Uint8List.fromList(utf8.encode('a,b\n1,2\n'))));
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const ValueKey('csv.table')), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(calls, 2);
    });

    testWidgets('表が広いとき、右端を越えて引いたぶんはビューワーへ(横)', (tester) async {
      final moved = <double>[];
      var ended = 0;
      final hooks = ViewerEdgeHooks(onHorizontal: moved.add, onVertical: (_) {}, onEnd: () => ended++, onZoomed: (_) {});
      final rows = [
        [for (var c = 0; c < 20; c++) 'とても長い見出し$c'],
        [for (var c = 0; c < 20; c++) '$c'],
      ];
      await tester.pumpWidget(host(CsvTableView(table: CsvTable(rows: rows, encoding: CsvEncoding.utf8, delimiter: ',', truncated: false), hooks: hooks)));
      // 左端で右へ引く = 前のメディアへ。
      await tester.drag(find.byKey(const ValueKey('csv.hscroll')), const Offset(200, 0));
      await tester.pumpAndSettle();
      expect(moved, isNotEmpty);
      expect(moved.every((d) => d > 0), isTrue);
      expect(ended, greaterThan(0));
    });
  });

  group('音声の再生バー (D-842)', () {
    testWidgets('再生 / 一時停止・時間・シークは離したときに 1 回', (tester) async {
      final src = _FakePlayback();
      await tester.pumpWidget(host(AudioPlayerBar(source: src)));
      expect(find.byKey(audioBarKey), findsOneWidget);
      expect(find.text('0:00 / 2:00'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('audio.play')));
      await tester.pump();
      expect(src.playing, isTrue);
      expect(find.byIcon(Icons.pause_circle_filled), findsOneWidget);
      src.position = const Duration(seconds: 30);
      src.notify();
      await tester.pump();
      expect(find.text('0:30 / 2:00'), findsOneWidget);
      // 引いている間は表示だけ、離したら 1 回だけ動かす。
      final slider = find.byKey(const ValueKey('audio.seek'));
      final gesture = await tester.startGesture(tester.getCenter(slider));
      await tester.pump();
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();
      expect(src.seeks, isEmpty);
      await gesture.up();
      await tester.pump();
      expect(src.seeks.length, 1);
      expect(src.seeks.single.inSeconds, inInclusiveRange(50, 100));
    });

    testWidgets('準備ができるまで / 失敗したら押せない', (tester) async {
      final src = _FakePlayback()..ready = false;
      await tester.pumpWidget(host(AudioPlayerBar(source: src)));
      await tester.tap(find.byKey(const ValueKey('audio.play')));
      await tester.pump();
      expect(src.playing, isFalse);
      expect(tester.widget<Slider>(find.byKey(const ValueKey('audio.seek'))).onChanged, isNull);
    });
  });

  group('PDF (D-844)', () {
    PdfLoader fake(int count, {Exception? error}) => (item, {cancelled}) async {
          if (error != null) throw error;
          return _FakePages(count);
        };

    testWidgets('ページの数と送り(ボタン・縦スワイプ)', (tester) async {
      await tester.pumpWidget(host(PdfFileView(item: file('a.pdf'), loader: fake(3))));
      await tester.pumpAndSettle();
      expect(find.text('1 / 3'), findsOneWidget);
      expect(find.byKey(const ValueKey('fake.page.0')), findsOneWidget);
      expect(tester.widget<RasqIconButton>(find.byKey(const ValueKey('pdf.prev'))).onPressed, isNull);
      await tester.tap(find.byKey(const ValueKey('pdf.next')));
      await tester.pumpAndSettle();
      expect(find.text('2 / 3'), findsOneWidget);
      await tester.fling(find.byKey(const ValueKey('pdf.pages')), const Offset(0, -400), 1500);
      await tester.pumpAndSettle();
      expect(find.text('3 / 3'), findsOneWidget);
      expect(tester.widget<RasqIconButton>(find.byKey(const ValueKey('pdf.next'))).onPressed, isNull);
      await tester.tap(find.byKey(const ValueKey('pdf.prev')));
      await tester.pumpAndSettle();
      expect(find.text('2 / 3'), findsOneWidget);
    });

    testWidgets('ダブルタップで拡大 → ビューワーへ知らせ、ページ送りを止める。もう一度で戻す', (tester) async {
      final zoomed = <bool>[];
      final hooks = ViewerEdgeHooks(onHorizontal: (_) {}, onVertical: (_) {}, onEnd: () {}, onZoomed: zoomed.add);
      await tester.pumpWidget(host(PdfFileView(item: file('a.pdf'), loader: fake(2), hooks: hooks)));
      await tester.pumpAndSettle();
      final page = find.byKey(const ValueKey('fake.page.0'));
      await tester.tap(page);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(page);
      await tester.pumpAndSettle();
      expect(zoomed, [true]);
      expect(tester.widget<PageView>(find.byKey(const ValueKey('pdf.pages'))).physics, isA<NeverScrollableScrollPhysics>());
      await tester.tap(page);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(page);
      await tester.pumpAndSettle();
      expect(zoomed, [true, false]);
    });

    testWidgets('最初のページで下へ引くと、閉じるへ渡す(縦)', (tester) async {
      final pulled = <double>[];
      final hooks = ViewerEdgeHooks(onHorizontal: (_) {}, onVertical: pulled.add, onEnd: () {}, onZoomed: (_) {});
      await tester.pumpWidget(host(PdfFileView(item: file('a.pdf'), loader: fake(3), hooks: hooks)));
      await tester.pumpAndSettle();
      await tester.drag(find.byKey(const ValueKey('pdf.pages')), const Offset(0, 150));
      await tester.pumpAndSettle();
      expect(pulled, isNotEmpty);
      expect(pulled.every((d) => d > 0), isTrue);
    });

    testWidgets('パスワード付きは案内だけ(やり直しは出さない)・ほかの失敗はやり直せる', (tester) async {
      await tester.pumpWidget(host(PdfFileView(key: const ValueKey('a'), item: file('a.pdf'), loader: fake(1, error: const PdfPasswordException()))));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('pdf.error')), findsOneWidget);
      expect(find.byKey(const ValueKey('file.retry')), findsNothing);
      await tester.pumpWidget(host(PdfFileView(key: const ValueKey('b'), item: file('a.pdf'), loader: fake(1, error: Exception('x')))));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('file.retry')), findsOneWidget);
    });
  });

  group('タイル (D-841 / D-842)', () {
    testWidgets('種類ごとのアイコン、音声は ▶ でその場の再生', (tester) async {
      final played = <int>[];
      final items = [file('a.m4a', id: 'a'), file('b.csv', id: 'b'), file('c.pdf', id: 'c'), file('d.zip', id: 'd')];
      await tester.pumpWidget(host(RasqMediaGrid(items: items, onTapTile: (_) {}, onPlayTile: played.add)));
      expect(find.byKey(const ValueKey('media.file.audio.a')), findsOneWidget);
      expect(find.byKey(const ValueKey('media.file.csv.b')), findsOneWidget);
      expect(find.byKey(const ValueKey('media.file.pdf.c')), findsOneWidget);
      expect(find.byKey(const ValueKey('media.file.other.d')), findsOneWidget);
      expect(find.byKey(const ValueKey('media.play.b')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('media.play.a')));
      expect(played, [0]);
    });
  });
}

class _FakePlayback extends ChangeNotifier implements PlaybackSource {
  @override
  bool ready = true;
  @override
  String? error;
  @override
  bool playing = false;
  @override
  Duration position = Duration.zero;
  @override
  Duration duration = const Duration(minutes: 2);
  final seeks = <Duration>[];

  void notify() => notifyListeners();

  @override
  Future<void> toggle() async {
    playing = !playing;
    notifyListeners();
  }

  @override
  Future<void> seekTo(Duration d) async {
    seeks.add(d);
    position = d;
    notifyListeners();
  }
}

class _FakePages implements PdfPages {
  _FakePages(this.count);
  @override
  final int count;
  @override
  Widget page(BuildContext context, int index) => Container(key: ValueKey('fake.page.$index'), width: 300, height: 400, color: Colors.white);
  @override
  Future<void> dispose() async {}
}

/// 本文を [chunk] バイトずつ流す http のクライアント。
class _StreamClient extends http.BaseClient {
  _StreamClient(this.body, {required this.chunk});
  final List<int> body;
  final int chunk;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    Stream<List<int>> s() async* {
      for (var i = 0; i < body.length; i += chunk) {
        yield body.sublist(i, i + chunk > body.length ? body.length : i + chunk);
      }
    }

    return http.StreamedResponse(s(), 200, contentLength: body.length);
  }
}
