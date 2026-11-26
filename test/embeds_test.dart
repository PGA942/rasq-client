import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rasq_client/features/plugins/slot_plugins.dart';
import 'package:rasq_client/features/web/embeds.dart';
import 'package:rasq_client/features/web/web_column.dart' show webColumnWebViewSupportedProvider;
import 'package:rasq_client/l10n/gen/app_localizations.dart';

/// 埋め込み (D-637〜D-639)。
void main() {
  final x = officialEmbedDecls.first;

  test('match の形: * は 1 区切り、ホストの頭の *. はサブドメイン、クエリは比べない、https だけ', () {
    expect(embedPatternMatches('https://x.com/*/status/*', Uri.parse('https://x.com/rasq/status/123?s=20')), isTrue);
    expect(embedPatternMatches('https://x.com/*/status/*', Uri.parse('https://x.com/rasq/status/123/photo/1')), isFalse);
    expect(embedPatternMatches('https://x.com/*/status/*', Uri.parse('http://x.com/rasq/status/1')), isFalse);
    expect(embedPatternMatches('https://*.x.com/*', Uri.parse('https://m.x.com/a')), isTrue);
    expect(embedPatternMatches('https://*.x.com/*', Uri.parse('https://x.com/a')), isFalse);
    expect(embedPatternMatches('https://www.youtube.com/watch', Uri.parse('https://www.youtube.com/watch?v=abc')), isTrue);
  });

  test('本文の中の最初の合う URL / 宣言の読み方', () {
    final hit = embedLinkIn('見て https://example.test/a と https://x.com/rasq/status/9。', officialEmbedDecls);
    expect((hit!.url.toString(), hit.decl.label), ('https://x.com/rasq/status/9', 'X'));
    expect(embedLinkIn('リンク無し', officialEmbedDecls), isNull);
    expect(EmbedDecl.fromJson({'match': ['https://a.test/*'], 'oembed': 'https://a.test/oembed?x=1', 'frameHosts': ['a.test']}, source: 'p'), isNull, reason: 'クエリ付きの口');
    expect(EmbedDecl.fromJson({'match': ['https://a.test/*'], 'oembed': 'https://a.test/oembed', 'frameHosts': ['*']}, source: 'p'), isNull, reason: 'どこでも');
    final d = EmbedDecl.fromJson({'match': ['https://a.test/*'], 'oembed': 'https://a.test/oembed', 'frameHosts': ['A.test'], 'params': {'url': 'no', 'dnt': 'true'}}, source: 'p')!;
    expect(d.frameHosts, {'a.test'});
    expect(d.params, {'dnt': 'true'});
    // マニフェスト: 権限 web.embed が無ければ読まない。
    final m = {'id': 't.e', 'name': 'E', 'version': '0.1.0', 'kind': 'view', 'embeds': [{'match': ['https://a.test/*'], 'oembed': 'https://a.test/oembed', 'frameHosts': ['a.test']}]};
    expect(SlotManifest.fromJson(m).embeds, isEmpty);
    expect(SlotManifest.fromJson({...m, 'permissions': ['web.embed']}).embeds.single.source, 't.e');
  });

  test('動く埋め込みの文書: CSP は frameHosts だけ、script は frameHosts の src だけ残す、文字だけのカード', () {
    const html = '<blockquote class="twitter-tweet"><p lang="ja">こんにちは &amp; <a href="https://t.co/x">link</a></p>&mdash; RASQ</blockquote>'
        '<script async src="https://platform.twitter.com/widgets.js"></script><script>alert(1)</script><script src="https://evil.test/x.js"></script>';
    final o = OEmbed.fromJson({'html': html, 'author_name': 'RASQ', 'provider_name': 'X'})!;
    expect(o.text, contains('こんにちは & link'));
    final doc = embedDocument(o, x);
    expect(doc, contains("script-src https://platform.twitter.com"));
    expect(doc, isNot(contains('evil.test')));
    expect(doc, isNot(contains('alert(1)')));
    expect(doc, contains('RasqEmbedHeight'));
    expect('https://platform.twitter.com/widgets.js'.allMatches(doc).length, 1);
  });

  test('oEmbed は端末から取り、1 日はメモリに。失敗は null', () async {
    var n = 0;
    final client = OEmbedClient(MockClient((r) async {
      n++;
      expect(r.url.queryParameters, containsPair('url', 'https://x.com/a/status/1'));
      expect(r.url.queryParameters, containsPair('omit_script', '1'));
      return r.url.queryParameters['url']!.endsWith('/1') ? http.Response(jsonEncode({'html': '<p>hi</p>'}), 200) : http.Response('no', 404);
    }));
    expect((await client.fetch(x, Uri.parse('https://x.com/a/status/1')))!.text, 'hi');
    await client.fetch(x, Uri.parse('https://x.com/a/status/1'));
    expect(n, 1);
  });

  test('明暗 (D-696): 背景の明るさから決め、文書と X / Bluesky の印、oEmbed の themeParam に渡す', () async {
    expect(embedBrightnessFor(const Color(0xFF101418)), Brightness.dark);
    expect(embedBrightnessFor(const Color(0xFFFAFAFA)), Brightness.light);
    final o = OEmbed.fromJson({'html': '<blockquote class="twitter-tweet" data-theme="light"><p>x</p></blockquote>'})!;
    final dark = embedDocument(o, x, brightness: Brightness.dark);
    expect(dark, contains('data-rasq-color-scheme="dark"'));
    expect(dark, contains('color-scheme:dark'));
    expect(dark, contains('data-theme="dark"'));
    expect(dark, isNot(contains('data-theme="light"')));
    expect(embedDocument(o, x), contains('data-theme="light"'));
    final bsky = officialEmbedDecls.firstWhere((d) => d.label == 'Bluesky');
    final b = OEmbed.fromJson({'html': '<blockquote class="bluesky-embed" data-bluesky-uri="at://x"><p>y</p></blockquote>'})!;
    expect(embedDocument(b, bsky, brightness: Brightness.dark), contains('data-bluesky-embed-color-mode="dark"'));
    // X は theme を引数で渡す。明暗ごとに別の答えとして覚える。YouTube は印だけ(引数なし)。
    final seen = <String?>[];
    final client = OEmbedClient(MockClient((r) async {
      seen.add(r.url.queryParameters['theme']);
      return http.Response(jsonEncode({'html': '<p>hi</p>'}), 200);
    }));
    await client.fetch(x, Uri.parse('https://x.com/a/status/1'), brightness: Brightness.dark);
    await client.fetch(x, Uri.parse('https://x.com/a/status/1'));
    await client.fetch(x, Uri.parse('https://x.com/a/status/1'), brightness: Brightness.dark);
    final yt = officialEmbedDecls.firstWhere((d) => d.label == 'YouTube');
    await client.fetch(yt, Uri.parse('https://youtu.be/a'), brightness: Brightness.dark);
    expect(seen, ['dark', 'light', null]);
    // プラグインの宣言の themeParam。url / format は使えない。
    final decl = {'match': ['https://a.test/*'], 'oembed': 'https://a.test/oembed', 'frameHosts': ['a.test']};
    expect(EmbedDecl.fromJson({...decl, 'themeParam': 'mode'}, source: 'p')!.themeParam, 'mode');
    expect(EmbedDecl.fromJson({...decl, 'themeParam': 'url'}, source: 'p')!.themeParam, isNull);
  });

  test('同時に動かすのは 2 つまで(古いものから戻す)', () {
    final s = EmbedLiveSlots();
    final a = Object(), b = Object(), c = Object();
    s.acquire(a);
    s.acquire(b);
    s.acquire(c);
    expect((s.isLive(a), s.isLive(b), s.isLive(c)), (false, true, true));
    s.release(b);
    expect(s.isLive(b), isFalse);
  });

  testWidgets('カード: 読み込み → 投稿者と本文、WebView を出せない端末ではカードのまま', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        oembedClientProvider.overrideWithValue(OEmbedClient(MockClient((_) async => http.Response.bytes(utf8.encode(jsonEncode({'html': '<blockquote><p>やあ</p></blockquote>', 'author_name': 'RASQ'})), 200)))),
        webColumnWebViewSupportedProvider.overrideWithValue(false),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: ListView(children: [EmbedCard(decl: x, url: Uri.parse('https://x.com/r/status/1'), liveFromStart: true)])),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('X · RASQ'), findsOneWidget);
    expect(find.text('やあ'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const ValueKey('embed.card.https://x.com/r/status/1')), findsOneWidget, reason: '動かさない');
  });
}
