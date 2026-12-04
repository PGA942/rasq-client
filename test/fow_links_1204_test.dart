import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/backend/rasq_account_page_api.dart';
import 'package:rasq_client/features/profile/account_preview_fow.dart';
import 'package:rasq_client/features/profile/icon_hash.dart';
import 'package:rasq_client/features/profile/public_page_meta.dart';
import 'package:rasq_client/features/users/hidden_follow_fow.dart';
import 'package:rasq_client/features/users/user_providers.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_client/shell/headers.dart';
import 'package:rasq_client/text/inline_spans.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

// 2026-12-04 の FOW・リンクまわり (D-788〜D-793)。
void main() {
  const bob = AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'bob');
  const user = UserSummary(id: 'bob', account: bob, displayName: 'ボブ');

  Widget app(Widget home, {List overrides = const []}) => ProviderScope(
        overrides: [...overrides.cast()],
        child: MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: RasqTheme.light(),
          home: home,
        ),
      );

  group('D-789 ImageHash(dHash)とサービスの名前', () {
    img.Image square(int seed, {int size = 64}) {
      final im = img.Image(width: size, height: size);
      for (var y = 0; y < size; y++) {
        for (var x = 0; x < size; x++) {
          final v = switch (seed) {
            0 => (x * 255 ~/ size),
            1 => (y * 255 ~/ size),
            _ => ((x ~/ 8 + y ~/ 8) % 2) * 255,
          };
          im.setPixelRgba(x, y, v, v, v, 255);
        }
      }
      return im;
    }

    test('同じ絵は大きさが違っても近く、違う絵は遠い', () {
      final a = dHash(square(0));
      final a2 = dHash(img.copyResize(square(0), width: 180, height: 180));
      final b = dHash(square(2));
      expect(hashDistance(a, a2), lessThanOrEqualTo(iconHashSimilarDistance));
      expect(hashDistance(a, b), greaterThan(iconHashSimilarDistance));
    });

    test('違うサービスで似たアイコン(または同じ URL)のときだけ名前を出す。アイコンが無ければ出す', () {
      final h1 = dHash(square(0)), h1b = dHash(img.copyResize(square(0), width: 128, height: 128)), h2 = dHash(square(2));
      final u = Uri.parse('https://a.example/icon.png'), v = Uri.parse('https://b.example/icon.png'), w = Uri.parse('https://c.example/icon.png');
      expect(
        serviceNameNeeded([
          (service: 'a.example', icon: u, hash: h1, mark: false),
          (service: 'b.example', icon: v, hash: h1b, mark: false),
          (service: 'c.example', icon: w, hash: h2, mark: false),
          (service: 'rasq', icon: null, hash: null, mark: true),
          (service: 'd.example', icon: null, hash: null, mark: false),
        ]),
        [true, true, false, false, true],
      );
      // 同じサービス(同じサーバーの 2 人)なら、同じアイコンでも名前は出さない。
      expect(
        serviceNameNeeded([
          (service: 'a.example', icon: u, hash: h1, mark: false),
          (service: 'a.example', icon: u, hash: h1, mark: false),
        ]),
        [false, false],
      );
    });
  });

  group('D-789 OGP', () {
    test('head から名前・画像・アイコン(apple-touch-icon を優先、相対は解決)・サイト名', () {
      final page = Uri.parse('https://www.pixiv.net/users/11');
      final m = parsePublicPageMeta('''<html><head>
        <meta property="og:site_name" content="pixiv"/>
        <meta property="og:title" content="pixiv事務局"/>
        <meta content="https://embed.pixiv.net/user_profile.php?id=11&amp;k=x" property="og:image"/>
        <link rel="shortcut icon" href="/favicon.ico"/>
        <link rel="apple-touch-icon" sizes="180x180" href="https://s.pximg.net/common/images/apple-touch-icon.png"/>
      </head>''', page);
      expect(m.title, 'pixiv事務局');
      expect(m.siteName, 'pixiv');
      expect(m.image.toString(), 'https://embed.pixiv.net/user_profile.php?id=11&k=x');
      expect(m.icon.toString(), 'https://s.pximg.net/common/images/apple-touch-icon.png');
    });

    test('読みに行くのは公開の https のドメインだけ', () {
      for (final bad in ['http://example.com/a', 'https://192.168.0.1/a', 'https://localhost/a', 'https://printer.local/a', 'https://a.example:8443/x', 'https://u:p@a.example/']) {
        expect(isPublicWebUrl(Uri.parse(bad)), isFalse, reason: bad);
      }
      expect(isPublicWebUrl(Uri.parse('https://www.pixiv.net/users/11')), isTrue);
    });

    test('プロフィールの URL のうち SNS のアカウント以外が OGP の候補', () {
      const p = UserProfile(
        summary: user,
        description: 'pixiv https://www.pixiv.net/users/11 / Bluesky https://bsky.app/profile/bob.bsky.social / https://example.test/@bob / https://misskey.io/@bob',
        fields: [ProfileField(name: 'Web', value: 'https://www.pixiv.net/users/11')],
      );
      expect(webLinksInProfile(p, viewing: bob), [Uri.parse('https://www.pixiv.net/users/11')]);
    });

    testWidgets('OGP からアイコンと名前が取れる URL はカードになり、印は右下', (tester) async {
      final pixiv = Uri.parse('https://www.pixiv.net/users/11');
      await tester.pumpWidget(app(const Scaffold(body: AccountPreviewBody(user: user)), overrides: [
        userProfileProvider.overrideWith((_, _) async => UserProfile(summary: user, description: 'イラスト $pixiv')),
        rasqAccountPageApiProvider.overrideWithValue(null),
        publicPageMetaProvider.overrideWith((_, url) async => url == pixiv
            ? PublicPageMeta(page: pixiv, title: 'ボブの絵', siteName: 'pixiv', image: Uri.parse('https://embed.pixiv.net/u.png'), icon: Uri.parse('https://s.pximg.net/i.png'))
            : null),
        iconHashProvider.overrideWith((_, _) async => null),
      ]));
      await tester.pumpAndSettle();
      final card = find.byKey(ValueKey('accountPreview.web.$pixiv'));
      expect(card, findsOneWidget);
      expect(find.descendant(of: card, matching: find.text('ボブの絵')), findsOneWidget);
      expect(find.descendant(of: card, matching: find.byKey(const ValueKey('accountPreview.image.server.pixiv'))), findsOneWidget);
      expect(find.descendant(of: card, matching: find.text('pixiv')), findsNothing, reason: '見分けられるアイコンなら名前は出さない');
    });
  });

  group('D-788 FOW の後ろは触れない', () {
    testWidgets('🔒 の説明 FOW が開いている間、後ろのボタンは押せず、外を押すと閉じる', (tester) async {
      final manager = OverlayManager();
      var pressed = 0;
      await tester.pumpWidget(app(
        OverlayHost(
          manager: manager,
          child: Scaffold(
            body: Consumer(builder: (context, ref, _) => Column(children: [
                  const SizedBox(height: 80),
                  ElevatedButton(key: const ValueKey('behind'), onPressed: () => pressed++, child: const Text('後ろ')),
                  Builder(builder: (anchor) => TextButton(
                        key: const ValueKey('open'),
                        onPressed: () => showHiddenFollowExplain(ref, anchor, key: 'following', visibility: FollowListVisibility.private, label: 'フォロー'),
                        child: const Text('開く'),
                      )),
                ])),
          ),
        ),
        overrides: [overlayManagerProvider.overrideWithValue(manager)],
      ));
      await tester.tap(find.byKey(const ValueKey('open')));
      await tester.pumpAndSettle();
      expect(manager.contains(hiddenFollowFowId), isTrue);
      expect(find.text('このユーザーは、フォローを非公開にしています'), findsOneWidget);
      expect(find.text('Misskey ではフォローリストを非公開にすることができます。'), findsOneWidget);
      expect(find.text('キャンセル'), findsOneWidget, reason: '見出しのキャンセル');
      await tester.tap(find.byKey(const ValueKey('behind')), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(pressed, 0);
      expect(manager.contains(hiddenFollowFowId), isFalse);
    });
  });

  testWidgets('D-791 設定へ移動は、いまのアカウントが Misskey のときだけ', (tester) async {
    Future<void> pump(SnsKind? kind) async {
      await tester.pumpWidget(app(
        Scaffold(body: HiddenFollowExplain(followers: true, visibility: FollowListVisibility.followers, onOpenSettings: () {})),
        overrides: [currentSnsSessionProvider.overrideWithValue(kind == null ? null : _FakeSession(AccountId(kind: kind, instance: 'x.test', handle: 'me')))],
      ));
      await tester.pumpAndSettle();
    }

    await pump(SnsKind.misskey);
    expect(find.text('このユーザーは、フォロワーをフォロワーにだけ公開しています'), findsOneWidget);
    expect(find.byKey(const ValueKey('hiddenFollow.settings')), findsOneWidget);
    await pump(SnsKind.mastodon);
    expect(find.byKey(const ValueKey('hiddenFollow.settings')), findsNothing);
  });

  group('D-792 リンクの中の MFM', () {
    test('ラベルに太字・絵文字・MFM の関数があれば、それを中に持つリンク', () {
      final spans = InlineSpans.parse(r'[**太字** :neko: $[x2 大きく]](https://example.com)', emojis: {'neko': Uri.parse('https://e.test/neko.png')});
      expect(spans, hasLength(1));
      final link = spans.single as RasqLinkSpan;
      expect(link.url.toString(), 'https://example.com');
      expect(link.text, '太字 :neko: 大きく');
      expect(link.children!.whereType<RasqTextSpan>().first.bold, isTrue);
      expect(link.children!.whereType<RasqEmojiSpan>(), hasLength(1));
      expect(link.children!.whereType<RasqTransformSpan>().single.fn, 'x2');
      // ふつうの文字だけなら従来どおり 1 つの文字のリンク。
      final plain = InlineSpans.parse('[ふつう](https://example.com)').single as RasqLinkSpan;
      expect((plain.text, plain.children), ('ふつう', null));
    });

    testWidgets('中の太字も MFM の箱の中の文字も、押すとリンク', (tester) async {
      final opened = <Uri>[];
      final spans = InlineSpans.parse(r'[**太字** $[spin 回る]](https://example.com)', onLink: opened.add);
      await tester.pumpWidget(MaterialApp(theme: RasqTheme.light(), home: Scaffold(body: Center(child: RasqRichText(spans)))));
      await tester.pump();
      bool tapText(String text) {
        for (final rt in tester.widgetList<RichText>(find.byType(RichText))) {
          var hit = false;
          rt.text.visitChildren((s) {
            if (s is TextSpan && s.text == text && s.recognizer is TapGestureRecognizer) {
              (s.recognizer! as TapGestureRecognizer).onTap!();
              hit = true;
              return false;
            }
            return true;
          });
          if (hit) return true;
        }
        return false;
      }

      expect(tapText('太字'), isTrue);
      expect(tapText('回る'), isTrue, reason: '箱(spin)の中の文字にもリンクの動き');
      expect(opened, [Uri.parse('https://example.com'), Uri.parse('https://example.com')]);
    });
  });

  testWidgets('D-793 ページヘッダーを押すと、ページのいちばん上へ(戻るは戻る)', (tester) async {
    final scroll = ScrollController();
    var backs = 0;
    await tester.pumpWidget(app(Scaffold(
      appBar: RasqPageHeader(title: '見出し', onBack: () => backs++),
      body: ListView.builder(controller: scroll, itemCount: 200, itemBuilder: (_, i) => SizedBox(height: 50, child: Text('$i'))),
    )));
    scroll.jumpTo(3000);
    await tester.pump();
    await tester.tap(find.text('見出し'));
    await tester.pumpAndSettle();
    expect(scroll.offset, 0);
    expect(backs, 0);
    scroll.jumpTo(1000);
    await tester.pump();
    await tester.tap(find.byIcon(Icons.arrow_back_ios_new));
    await tester.pumpAndSettle();
    expect(backs, 1);
    expect(scroll.offset, 1000, reason: 'ボタンはヘッダーの短押しより先');
  });
}

class _FakeSession implements SnsSession {
  _FakeSession(this.account);
  @override
  final AccountId account;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
