import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/post/open_link.dart';
import 'package:rasq_client/features/post/post_resolve.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/features/home/post_row.dart';
import 'package:rasq_client/features/post/post_detail_screen.dart';
import 'package:rasq_client/features/web/embeds.dart';
import 'package:rasq_client/features/web/web_column.dart' show webColumnWebViewSupportedProvider;
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

class _Http implements HttpClient {
  _Http(this.bytes);
  final List<int> bytes;
  @override
  Future<HttpClientRequest> getUrl(Uri url) async => _Request(bytes);
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Request implements HttpClientRequest {
  _Request(this.bytes);
  final List<int> bytes;
  @override
  Future<HttpClientResponse> close() async => _Response(bytes);
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Response extends Stream<List<int>> implements HttpClientResponse {
  _Response(this.bytes);
  final List<int> bytes;
  @override
  int get statusCode => 200;
  @override
  int get contentLength => bytes.length;
  @override
  HttpClientResponseCompressionState get compressionState => HttpClientResponseCompressionState.notCompressed;
  @override
  StreamSubscription<List<int>> listen(void Function(List<int> event)? onData, {Function? onError, void Function()? onDone, bool? cancelOnError}) =>
      Stream.value(bytes).listen(onData, onError: onError, onDone: onDone, cancelOnError: cancelOnError);
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

List<int> _animated({required bool gif}) {
  img.Image frame(int red) {
    final f = img.Image(width: 400, height: 300)..frameDuration = 100;
    img.fill(f, color: img.ColorRgb8(red, 40, 40));
    return f;
  }

  final image = frame(10)..addFrame(frame(250));
  return gif ? img.encodeGif(image) : img.encodePng(image);
}

/// スレッド展開画面の見え方 (D-647 / D-649 / D-650)、隠したメディアのぼかし (D-648)、つまめるバー (D-651)。
void main() {
  final acc = fakeSession().account;
  final author = UserSummary(id: 'u', account: acc, displayName: 'テスター');
  Post post(String id, String body, {String? parent, Post? replyTo, String? cw, List<MediaItem> media = const [], Map<String, int> counts = const {}}) => Post(
      id: id, account: acc, author: author, createdAt: DateTime(2026, 11, 22), body: body, replyToId: parent, replyTo: replyTo, contentWarning: cw, media: media, counts: counts);
  MediaItem gif(String id, {bool sensitive = false}) => MediaItem(id: id, type: MediaType.gif, url: Uri.parse('https://example.test/$id.gif'), sensitive: sensitive);

  test('連合したコピーの ID と異なる元投稿の ID を URL から引く', () async {
    const origin = AccountId(kind: SnsKind.misskey, instance: 'origin.test', handle: 'viewer');
    final url = Uri.parse('https://origin.test/notes/origin123');
    final copy = Post(id: 'copy456', account: acc, author: author, createdAt: DateTime(2026), body: 'copy', url: url);
    final original = Post(id: 'origin123', account: origin, author: author, createdAt: DateTime(2026), body: 'original', url: url);
    final session = AccountSession(account: origin, pluginId: 'test.fake', token: 'test', createdAt: DateTime(2026));
    final container = ProviderContainer.test(overrides: [
      usableSessionsProvider.overrideWithValue([session]),
      pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: (_) => [original]))),
    ]);
    expect(await container.read(postResolverProvider)(copy, origin), same(original));
  });

  test('D-722: ほかのサーバーのアカウントへ切り替え: 検索で引けなくても、投稿の URL から引く(Misskey の ap/show)', () async {
    const other = AccountId(kind: SnsKind.misskey, instance: 'misskey.io', handle: 'viewer');
    final url = Uri.parse('https://mi.example/notes/abc');
    final mine = Post(id: 'abc', account: acc, author: author, createdAt: DateTime(2026), body: '本文', url: url);
    final there = Post(id: 'zzz999', account: other, author: author, createdAt: DateTime(2026), body: '本文', url: url);
    final session = AccountSession(account: other, pluginId: 'test.fake', token: 'test', createdAt: DateTime(2026));
    final container = ProviderContainer.test(overrides: [
      usableSessionsProvider.overrideWithValue([session]),
      pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: (_) => [there]))),
    ]);
    expect(await container.read(postResolverProvider)(mine, other), same(there));
  });

  Future<void> pump(WidgetTester tester, List<Post> timeline, {Thread? thread, Map<String, Thread> others = const {}, List<Uri>? fetched, List<Uri>? opened}) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(MemorySessionStorage({SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': acc.key})})),
        pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: (_) => timeline))),
        if (thread != null) threadProvider.overrideWith((ref, k) async => others[k.id] ?? thread),
        if (opened != null) externalUrlLauncherProvider.overrideWithValue((uri) async => opened.add(uri)),
        webColumnWebViewSupportedProvider.overrideWithValue(false),
        oembedClientProvider.overrideWithValue(OEmbedClient(MockClient((r) async {
          fetched?.add(r.url);
          return http.Response(jsonEncode({'html': '<p>embed</p>', 'author_name': 'X'}), 200);
        }))),
      ],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
  }

  Finder inReply(String id, String key) =>
      find.descendant(of: find.byKey(ValueKey('threadReply.${post(id, '').key}')), matching: find.byKey(ValueKey(key)));

  for (final isGif in [true, false]) {
    testWidgets('隠した動く${isGif ? ' GIF' : ' APNG'} は、長辺 12 画素の 1 コマだけを引き伸ばす (D-648)', (tester) async {
      final bytes = _animated(gif: isGif);
      PaintingBinding.instance.imageCache.clear();
      debugNetworkImageHttpClientProvider = () => _Http(bytes);
      try {
        await tester.pumpWidget(MaterialApp(
          theme: RasqTheme.light(),
          home: Scaffold(body: SizedBox(width: 300, child: RasqMediaGrid(items: [gif(isGif ? 'g' : 'a', sensitive: true)]))),
        ));
        for (var i = 0; i < 40 && find.byType(RawImage).evaluate().isEmpty; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
          await tester.pump();
        }
        final raw = tester.widget<RawImage>(find.byType(RawImage));
        expect((raw.image!.width, raw.image!.height), (12, 9), reason: '元の 400×300 のままではない');
        await tester.pump(const Duration(milliseconds: 300));
        expect(identical(tester.widget<RawImage>(find.byType(RawImage)).image, raw.image), isTrue, reason: '動かさない');
        await tester.pumpWidget(const SizedBox());
      } finally {
        debugNetworkImageHttpClientProvider = null;
        PaintingBinding.instance.imageCache.clear();
      }
    });
  }

  testWidgets('CW の GIF は、小表示(スレッドの引用など)でもぼかす', (tester) async {
    await tester.pumpWidget(const SizedBox());
    await pump(tester, [post('t', 'ふつう')]);
    final context = tester.element(find.byType(PostRow).first);
    unawaited(Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => Scaffold(body: InlinePostFrame(post: post('q', '本文', cw: '注意', media: [gif('q')]))))));
    await tester.pumpAndSettle();
    expect(find.byType(RasqBlurredImage), findsOneWidget);
  });

  testWidgets('埋め込みは TL に出さず取りにも行かない。スレッドでは出す (D-647)', (tester) async {
    final fetched = <Uri>[];
    final p = post('p', '見て https://x.com/rasq/status/9');
    await pump(tester, [p], thread: Thread(post: p), fetched: fetched);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(EmbedCard), findsNothing);
    expect(fetched, isEmpty);
    await tester.tap(find.byType(RasqTimestamp).first);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(PostDetailScreen), findsOneWidget);
    expect(find.byType(EmbedCard), findsOneWidget);
    expect(fetched, hasLength(1));
  });

  testWidgets('線の下側は、さらに返信がある返信だけ。上側はそのまま (D-649)', (tester) async {
    final p = post('p', '開いた投稿');
    final a = post('a', '返信のある返信', parent: 'p');
    final b = post('b', '返信の無い返信', parent: 'p');
    final c = post('c', 'まだ読んでいない返信がある', parent: 'p', counts: {'reply': 2});
    final a1 = post('a1', '孫', parent: 'a', replyTo: a);
    await pump(tester, [p], thread: Thread(post: p, descendants: [a, b, c, a1]));
    await tester.tap(find.text('開いた投稿'));
    await tester.pumpAndSettle();
    for (final id in ['a', 'a1', 'b', 'c']) {
      expect(inReply(id, 'postTile.threadAbove'), findsWidgets, reason: id);
    }
    expect(inReply('a1', 'postTile.threadBelow'), findsNothing);
    expect(inReply('a', 'postTile.threadBelow'), findsOneWidget);
    expect(inReply('b', 'postTile.threadBelow'), findsNothing);
    expect(inReply('c', 'postTile.threadBelow.dashed'), findsOneWidget);
  });

  testWidgets('返信が 1 件ならそのまま続けて読み込み、2 件以上なら直下に「さらに表示」(線は点線)。押すとその場に広がる', (tester) async {
    final p = post('p', '開いた投稿');
    final one = post('one', '返信が 1 件', parent: 'p', counts: {'reply': 1});
    final many = post('many', '返信が 2 件', parent: 'p', counts: {'reply': 2});
    final oneKid = post('one1', '読み込んだ返信', parent: 'one');
    final m1 = post('m1', '広げた返信 1', parent: 'many');
    final m2 = post('m2', '広げた返信 2', parent: 'many');
    await pump(tester, [p], thread: Thread(post: p, descendants: [one, many]), others: {
      'one': Thread(post: one, descendants: [oneKid]),
      'many': Thread(post: many, descendants: [m1, m2]),
    });
    await tester.tap(find.text('開いた投稿'));
    await tester.pumpAndSettle();
    // 1 件: スレッドに無くても、その投稿のスレッドを読んでそのまま出す(ボタンは無い)。
    expect(find.text('読み込んだ返信'), findsOneWidget);
    expect(find.byKey(ValueKey('threadReply.more.${one.key}')), findsNothing);
    expect(inReply('one', 'postTile.threadBelow'), findsOneWidget);
    // 2 件以上: 直下に「さらに表示」、線は点線。まだ読まない。
    final more = find.byKey(ValueKey('threadReply.more.${many.key}'));
    expect(more, findsOneWidget);
    expect(inReply('many', 'postTile.threadBelow.dashed'), findsOneWidget);
    expect(find.text('広げた返信 1'), findsNothing);
    // 全体の下の(押しても何もしない)「さらに表示」は無くなった。
    expect(find.text('さらに表示'), findsOneWidget);
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(find.text('広げた返信 1'), findsOneWidget);
    expect(find.text('広げた返信 2'), findsOneWidget);
    expect(more, findsNothing);
    expect(inReply('many', 'postTile.threadBelow.dashed'), findsNothing);
  });

  testWidgets('省略表示: 高さ 80、アイコンの隣に正方形の見本、押すとその場でふつうの形 (D-650)', (tester) async {
    final noImage = post('r', '画像なし');
    final parent = post('pa', '隠した本文', parent: 'r', cw: '注意', media: [gif('pa')]);
    final p = post('p', '開いた投稿', parent: 'pa');
    await pump(tester, [p], thread: Thread(post: p, ancestors: [noImage, parent]));
    await tester.tap(find.text('開いた投稿'));
    await tester.pumpAndSettle();

    final tiles = find.byType(RasqReplyParentTile);
    expect(tiles, findsNWidgets(2));
    expect(find.descendant(of: tiles.at(0), matching: find.byKey(const ValueKey('replyParent.preview'))), findsNothing);
    expect(tester.getSize(tiles.at(0)).height, 80, reason: 'いままでの 47 の 1.7 倍');
    final preview = find.descendant(of: tiles.at(1), matching: find.byKey(const ValueKey('replyParent.preview')));
    expect(tester.getSize(preview), const Size(64, 64));
    expect(find.descendant(of: preview, matching: find.byType(RasqBlurredImage)), findsOneWidget, reason: 'CW の画像はぼかす');
    final avatar = tester.getRect(find.descendant(of: tiles.at(1), matching: find.byType(RasqAvatar)));
    final name = tester.getRect(find.descendant(of: tiles.at(1), matching: find.text('テスター')));
    final square = tester.getRect(preview);
    expect(square.left, inInclusiveRange(avatar.right, avatar.right + 10));
    expect(name.left, greaterThan(square.right));
    expect(find.text('隠した本文'), findsNothing);

    await tester.tap(tiles.at(1));
    await tester.pumpAndSettle();
    expect(find.byType(RasqReplyParentTile), findsOneWidget);
    expect(find.byKey(ValueKey('threadParent.open.${parent.key}')), findsOneWidget);
    expect(find.byType(RasqContentWarning), findsOneWidget);
    expect(find.text('隠した本文'), findsNothing, reason: '開いても CW は CW のまま');
  });

  testWidgets('CW の長文は既読でも畳まない: スレッドでも、戻った TL でも注意書きのまま (D-652)', (tester) async {
    final p = post('p', '秘密の本文 ' * 40, cw: 'ネタバレ注意', media: [gif('cw')]);
    await pump(tester, [p], thread: Thread(post: p));
    await tester.tap(find.text('ネタバレ注意'));
    await tester.pumpAndSettle();
    expect(find.byType(PostDetailScreen), findsOneWidget);
    void hidden() {
      expect(find.text('ネタバレ注意'), findsWidgets);
      expect(find.textContaining('秘密の本文', findRichText: true), findsNothing);
      expect(find.byType(RasqCollapsedPost), findsNothing);
    }

    hidden();
    await tester.tap(find.byTooltip('戻る').first);
    await tester.pumpAndSettle();
    expect(find.byType(PostDetailScreen), findsNothing);
    hidden();
  });

  testWidgets('TL のバーをつまんで動かせる (D-651)', (tester) async {
    await pump(tester, [for (var i = 0; i < 60; i++) post('$i', '投稿 $i')]);
    final list = find.descendant(of: find.byType(RasqSlideBar), matching: find.byType(CustomScrollView)).first;
    await tester.drag(list, const Offset(0, -120));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final position = tester.state<ScrollableState>(find.descendant(of: list, matching: find.byType(Scrollable)).first).position;
    final before = position.pixels;
    expect(before, greaterThan(0));
    final box = tester.getRect(find.byType(RasqSlideBar).first);
    final g = await tester.startGesture(Offset(box.right - 5, box.top + 30));
    await tester.pump();
    await g.moveBy(const Offset(0, 20));
    await tester.pump();
    await g.moveBy(const Offset(0, 300));
    await tester.pump();
    await g.up();
    expect(position.pixels, greaterThan(before + 600), reason: '指で送った分よりずっと先へ');
    await tester.pumpAndSettle(const Duration(seconds: 2));
  });

  testWidgets('元のサーバーで読むボタン: 投稿が読んでいるアカウントのサーバーの外にあるときだけ (2026-11-26)', (tester) async {
    final remoteAuthor = UserSummary(id: 'r', account: const AccountId(kind: SnsKind.misskey, instance: 'remote.example', handle: 'r'), displayName: 'よそ');
    final local = post('l1', 'ここの投稿');
    final remote = Post(id: 'r1', account: acc, author: remoteAuthor, createdAt: DateTime(2026, 11, 26), body: 'よその投稿', url: Uri.parse('https://remote.example/notes/r1'));
    final opened = <Uri>[];
    await pump(tester, [local, remote], thread: Thread(post: local), others: {'r1': Thread(post: remote)}, opened: opened);
    await tester.tap(find.text('ここの投稿'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('post.readOnOrigin')), findsNothing);
    await tester.tap(find.byIcon(Icons.arrow_back_ios_new).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('よその投稿'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('post.readOnOrigin')), findsOneWidget);
    expect(find.byTooltip('元のサーバー(remote.example)で読む'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('post.readOnOrigin')));
    await tester.pumpAndSettle();
    expect(opened, [remote.url]);
  });
}
