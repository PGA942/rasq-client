import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/text/inline_spans.dart';
import 'package:rasq_design/rasq_design.dart';

/// MFM の中のリンクも、長押しでリンクの FOW (D-917 のメニュー)。
void main() {
  Future<List<RasqContentTarget>> press(WidgetTester tester, String mfm, String at) async {
    final hits = <RasqContentTarget>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: RasqContentMenuScope(
          onLongPress: (_, t, _) => hits.add(t),
          child: RasqRichText(InlineSpans.parse(mfm, onLink: (_) {})),
        ),
      ),
    ));
    // 動く MFM(spin など)は止まらないので、時間を進めるだけ。
    await tester.pump(const Duration(milliseconds: 100));
    await tester.longPress(find.textContaining(at, findRichText: true).last);
    await tester.pump(const Duration(milliseconds: 100));
    return hits;
  }

  for (final (name, mfm, at) in [
    ('ふつうのリンク', 'みて https://a.test/x', 'a.test'),
    ('ラベルつきのリンク', '[ねこ](https://a.test/x)', 'ねこ'),
    ('太字のラベル', '[**ねこ**](https://a.test/x)', 'ねこ'),
    ('箱の中の URL', r'$[x2 https://a.test/x]', 'a.test'),
    ('箱の中のラベルつきリンク', r'$[border [ねこ](https://a.test/x)]', 'ねこ'),
    ('ラベルの中に箱', r'[$[x2 ねこ]](https://a.test/x)', 'ねこ'),
    ('跳ねる箱の中のリンク', r'$[jump [ねこ](https://a.test/x)]', 'ねこ'),
    ('ゼリーの箱の中の URL', r'$[jelly https://a.test/x]', 'a.test'),
  ]) {
    testWidgets(name, (tester) async {
      final hits = await press(tester, mfm, at);
      expect(hits.whereType<RasqLinkTarget>().map((t) => t.url.toString()), contains('https://a.test/x'));
    });
  }
}
