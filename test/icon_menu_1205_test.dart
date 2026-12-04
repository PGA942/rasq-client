import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/backend/rasq_account_page_api.dart';
import 'package:rasq_client/features/post/open_link.dart';
import 'package:rasq_client/features/profile/account_preview_fow.dart';
import 'package:rasq_client/features/profile/icon_hash.dart';
import 'package:rasq_client/features/profile/public_page_meta.dart';
import 'package:rasq_client/features/profile/rasq_links_on_sns_profile.dart';
import 'package:rasq_client/features/users/user_providers.dart';
import 'package:rasq_client/features/web/tile_link.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

// 2026-12-05 のアイコンの長押しのメニューの続き (D-794・D-795)。
void main() {
  const bob = AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'bob');
  const user = UserSummary(id: 'bob', account: bob, displayName: 'ボブ');
  final pixiv = Uri.parse('https://www.pixiv.net/users/11');
  final profile = UserProfile(
    summary: user,
    description: 'Mastodon は @bob@masto.example / イラスト $pixiv',
    fields: const [ProfileField(name: 'Bluesky', value: 'https://bsky.app/profile/bob.bsky.social')],
  );

  Future<OverlayManager> pump(WidgetTester tester, Widget body) async {
    final manager = OverlayManager();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        overlayManagerProvider.overrideWithValue(manager),
        userProfileProvider.overrideWith((_, _) async => profile),
        rasqAccountPageApiProvider.overrideWithValue(null),
        usableSessionsProvider.overrideWithValue(const []),
        publicPageMetaProvider.overrideWith((_, url) async => url == pixiv
            ? PublicPageMeta(page: pixiv, title: 'ボブの絵', siteName: 'pixiv', image: Uri.parse('https://embed.pixiv.net/u.png'), icon: Uri.parse('https://s.pximg.net/i.png'))
            : null),
        iconHashProvider.overrideWith((_, _) async => null),
        externalUrlLauncherProvider.overrideWithValue((_) async {}),
        inAppBrowserLauncherProvider.overrideWithValue((_) async => false),
      ],
      child: MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: RasqTheme.light(),
        home: OverlayHost(manager: manager, child: Scaffold(body: body)),
      ),
    ));
    await tester.pumpAndSettle();
    return manager;
  }

  testWidgets('D-794 プレビューのカードのアイコンを長押し → 開き方の FOW。短押しは拡大のまま', (tester) async {
    final manager = await pump(tester, const AccountPreviewBody(user: user));
    final icon = find.byKey(const ValueKey('accountPreview.image.user.ボブの絵'));
    expect(icon, findsOneWidget);

    await tester.longPress(icon);
    await tester.pumpAndSettle();
    expect(manager.contains('tileLink.destinations'), isTrue);
    expect(manager.contains('accountPreview.image'), isFalse);
    manager.close('tileLink.destinations');
    await tester.pumpAndSettle();

    await tester.tap(icon);
    await tester.pumpAndSettle();
    expect(manager.contains('accountPreview.image'), isTrue);
    expect(manager.contains('tileLink.destinations'), isFalse);
  });

  testWidgets('D-795 ユーザーページのアカウント欄は、プレビューと同じ数(自己紹介のアカウントと OGP の URL も)', (tester) async {
    await pump(tester, RasqLinksOnSnsProfile(profile: profile));
    final section = find.byKey(const ValueKey('snsProfile.rasq'));
    expect(section, findsOneWidget);
    // 自己紹介の Mastodon(前は省いていた)・追加情報の Bluesky・OGP の Pixiv。
    expect(find.byKey(const ValueKey('rasqPage.tile.fediverse:masto.example:bob')), findsOneWidget);
    expect(find.byKey(const ValueKey('rasqPage.tile.bluesky:bsky.social:bob.bsky.social')), findsOneWidget);
    final web = find.byKey(ValueKey('snsProfile.web.$pixiv'));
    expect(web, findsOneWidget);
    expect(find.descendant(of: web, matching: find.text('ボブの絵')), findsOneWidget);
    expect(find.descendant(of: web, matching: find.text('pixiv')), findsOneWidget);
    final pageCount = find.descendant(of: section, matching: find.byType(InkWell)).evaluate().length;

    // プレビューのカード(見ている本人のカードを除く)と同じ数。
    await pump(tester, const AccountPreviewBody(user: user));
    final previewCount = find.byWidgetPredicate((w) => w is InkWell && '${w.key}'.contains('accountPreview.tile.') || w is InkWell && '${w.key}'.contains('accountPreview.web.')).evaluate().length;
    expect(pageCount, 3);
    expect(previewCount, pageCount);

    // 長押しでプレビューと同じ開き方の FOW。
    await pump(tester, RasqLinksOnSnsProfile(profile: profile));
    final m = ProviderScope.containerOf(tester.element(find.byType(RasqLinksOnSnsProfile))).read(overlayManagerProvider);
    await tester.longPress(find.byKey(ValueKey('snsProfile.web.$pixiv')));
    await tester.pumpAndSettle();
    expect(m.contains('tileLink.destinations'), isTrue);
  });

  test('D-795 profileAccountTiles: つないでいるものを先に、自己紹介・追加情報・URL 欄を後ろに、本人は除く', () {
    final tiles = profileAccountTiles(profile, viewing: bob);
    expect([for (final t in tiles) '${t.instance}:${t.handle}'], ['masto.example:bob', 'bsky.social:bob.bsky.social']);
    final self = profileAccountTiles(UserProfile(summary: user, description: '@bob@example.test'), viewing: bob);
    expect(self, isEmpty);
  });
}
