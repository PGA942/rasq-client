import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/rasq_links.dart';
import 'package:rasq_client/app/rasq_open_link.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/backend/orgate_client.dart' show centralBaseUrlProvider;
import 'package:rasq_client/features/post/open_link.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

/// 文字だけの共有のリンク (D-646): `<Central>/app/open#…` を Web クライアント / アプリで開く。
void main() {
  final central = Uri.parse('https://rasq.example/api/v1');
  const viewer = AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'tester');

  group('形', () {
    Post post(SnsKind kind, String id, {Uri? url, String authorHost = 'example.test'}) {
      final me = AccountId(kind: kind, instance: 'example.test', handle: 'me');
      return Post(id: id, account: me, author: UserSummary(id: 'u', account: AccountId(kind: kind, instance: authorHost, handle: 'hana'), displayName: 'はな'), createdAt: DateTime(2026), body: '', url: url);
    }

    test('投稿 → リンク → 同じ投稿', () {
      for (final (p, fragment, original) in [
        (post(SnsKind.misskey, '9abcXYZ'), 'p/misskey/example.test/9abcXYZ', 'https://example.test/notes/9abcXYZ'),
        (post(SnsKind.mastodon, '123', url: Uri.parse('https://other.example/@hana/456')), 'p/mastodon/other.example/456/hana', 'https://other.example/@hana/456'),
        (post(SnsKind.mastodon, '123', url: Uri.parse('https://pleroma.example/notice/Zz'), authorHost: 'pleroma.example'), 'p/mastodon/example.test/123/hana@pleroma.example', 'https://example.test/@hana@pleroma.example/123'),
        (post(SnsKind.bluesky, 'at://did:plc:abc/app.bsky.feed.post/3kq'), 'p/bluesky/bsky.app/did:plc:abc/3kq', 'https://bsky.app/profile/did:plc:abc/post/3kq'),
      ]) {
        final target = RasqOpenTarget.ofPost(p)!;
        final url = target.webUrl(central);
        expect('$url', 'https://rasq.example/app/open#$fragment');
        expect(url.path, '/app/open', reason: 'どの投稿かはサーバーへ送らない(# の後ろ)');
        expect(url.query, isEmpty);
        expect('${RasqOpenTarget.parse(url.fragment)!.originalUrl}', original);
        expect(rasqOpenTargetIn(url, central)?.fragment, fragment);
        expect('${target.appUrl}', 'rasq://open#$fragment');
        expect(rasqDeepLinkLocation(target.appUrl), '${Routes.openLink}#$fragment');
      }
    });

    test('D-871: 専用ホストの Web クライアントがあれば、共有のリンクはその /open', () {
      final target = RasqOpenTarget.ofPost(post(SnsKind.misskey, '9abcXYZ'))!;
      final url = target.webUrl(central, webApp: 'https://apps.rasq.example/');
      expect('$url', 'https://apps.rasq.example/open#p/misskey/example.test/9abcXYZ');
      expect(rasqOpenTargetIn(url, central, webApp: 'https://apps.rasq.example')?.fragment, 'p/misskey/example.test/9abcXYZ');
      // 前の形(Central の /app/open)も読める。専用ホストの /app/open や、よそのホストの /open は読まない。
      expect(rasqOpenTargetIn(target.webUrl(central, webApp: ''), central, webApp: 'https://apps.rasq.example')?.fragment, 'p/misskey/example.test/9abcXYZ');
      expect(rasqOpenTargetIn(Uri.parse('https://apps.rasq.example/app/open#p/misskey/example.test/abc'), central, webApp: 'https://apps.rasq.example'), isNull);
      expect(rasqOpenTargetIn(Uri.parse('https://evil.example/open#p/misskey/example.test/abc'), central, webApp: 'https://apps.rasq.example'), isNull);
      // 形の悪い設定は無いのと同じ。
      expect('${target.webUrl(central, webApp: 'apps.rasq.example')}', startsWith('https://rasq.example/app/open#'));
    });

    test('ユーザー', () {
      const u = UserSummary(id: 'u', account: AccountId(kind: SnsKind.misskey, instance: 'remote.example', handle: 'taro'), displayName: 'た');
      final t = RasqOpenTarget.ofUser(u)!;
      expect(t.fragment, 'u/misskey/remote.example/taro');
      expect('${t.originalUrl}', 'https://remote.example/@taro');
    });

    test('形の違うもの・よそのサーバーのリンクは受けない', () {
      for (final bad in [
        '',
        'p',
        'p/misskey/localhost/abc',
        'p/misskey/127.0.0.1/abc',
        'p/misskey/evil.example@good.example/abc',
        'p/misskey/evil.example:8080/abc',
        'p/misskey/example.test/../admin',
        'p/misskey/example.test/a?b',
        'p/mastodon/example.test/abc/hana',
        'p/mastodon/example.test/1/a%2Fb',
        'p/bluesky/evil.example/did:plc:abc/3kq',
        'p/mixi2/mixi.social/1',
        'u/misskey/example.test/ta ro',
        'x/misskey/example.test/abc',
      ]) {
        expect(RasqOpenTarget.parse(bad), isNull, reason: bad);
      }
      expect(rasqOpenTargetIn(Uri.parse('https://evil.example/app/open#p/misskey/example.test/abc'), central), isNull);
      expect(rasqOpenTargetIn(Uri.parse('https://rasq.example:8443/app/open#p/misskey/example.test/abc'), central), isNull);
      expect(rasqOpenTargetIn(Uri.parse('https://rasq.example/app/vc#p/misskey/example.test/abc'), central), isNull);
    });

    test('未ログインでも着地の画面は開ける', () {
      expect(entryRedirect(loc: Routes.openLink, loggedIn: false, ledger: null, signedInCentral: null), isNull);
    });
  });

  group('開く', () {
    Future<(ProviderContainer, List<Uri>)> pump(WidgetTester tester, {bool setting = true}) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final storage = MemorySessionStorage({
        SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key}),
      });
      final opened = <Uri>[];
      final plugin = FakeSnsPlugin(
        posts: (_) => [Post(id: 'abc123', account: viewer, author: const UserSummary(id: 'u', account: viewer, displayName: '作者'), createdAt: DateTime.now(), body: '共有された投稿')],
      );
      await tester.pumpWidget(ProviderScope(
        overrides: [
          sessionStorageProvider.overrideWithValue(storage),
          pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(plugin)),
          centralBaseUrlProvider.overrideWithValue(central),
          externalUrlLauncherProvider.overrideWithValue((u) async => opened.add(u)),
          openRasqLinksInAppProvider.overrideWith((ref) async => setting),
        ],
        child: const RasqApp(),
      ));
      await tester.pumpAndSettle();
      return (ProviderScope.containerOf(tester.element(find.byType(RasqApp))), opened);
    }

    testWidgets('rasq://open → その投稿', (tester) async {
      final (container, _) = await pump(tester);
      container.read(routerProvider).go('rasq://open#p/misskey/example.test/abc123');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('openLink.screen')), findsNothing);
      expect(find.text('共有された投稿'), findsWidgets);
    });

    testWidgets('開けるアカウントが無ければ、元のサービスで開くボタン', (tester) async {
      final (container, opened) = await pump(tester);
      container.read(routerProvider).go('${Routes.openLink}#p/mastodon/other.example/55/hana');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('openLink.screen')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('openLink.original')));
      await tester.pumpAndSettle();
      expect('${opened.single}', 'https://other.example/@hana/55');
    });

    testWidgets('アプリの中のリンク: 初期設定でアプリの中へ。切ればブラウザ', (tester) async {
      final link = Uri.parse('https://rasq.example/app/open#p/misskey/example.test/abc123');
      final (_, opened) = await pump(tester);
      await openLinkFromPost(tester.element(find.text('共有された投稿').first), link);
      await tester.pumpAndSettle();
      expect(opened, isEmpty);
    });

    testWidgets('設定を切っているとブラウザ', (tester) async {
      final link = Uri.parse('https://rasq.example/app/open#p/misskey/example.test/abc123');
      final (_, opened) = await pump(tester, setting: false);
      await openLinkFromPost(tester.element(find.text('共有された投稿').first), link);
      await tester.pumpAndSettle();
      expect(opened, [link]);
    });
  });
}
