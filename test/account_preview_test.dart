import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/backend/orgate_client.dart';
import 'package:rasq_client/backend/server_info_api.dart';
import 'package:rasq_client/backend/rasq_account_page_api.dart';
import 'package:rasq_client/features/profile/account_preview_fow.dart';
import 'package:rasq_client/features/profile/rasq_account_page_screen.dart';
import 'package:rasq_client/features/profile/sns_tile_metadata.dart';
import 'package:rasq_client/features/users/user_providers.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

// D-776: アイコンの長押しで、RASQ アカウントと、ほかの SNS のアカウント(RASQ でつないだもの・自己紹介 / 追加情報にあるもの)。
void main() {
  const bob = AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'bob');
  const user = UserSummary(id: 'bob', account: bob, displayName: 'ボブ');

  Future<void> pump(WidgetTester tester, List<Override> overrides) async {
    await tester.pumpWidget(ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: AccountPreviewBody(user: user)),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('RASQ アカウント(印と「RASQ」)と、つないだ SNS と、自己紹介に書いてある SNS(本人は省く)', (tester) async {
    final owner = RasqSnsOwner.fromJson({
      'account': {'id': 'a', 'handle': 'taro', 'displayName': 'タロ'},
      'snsAccounts': [
        {'kind': 'misskey', 'instance': 'example.test', 'handle': 'bob'},
        {'kind': 'mastodon', 'instance': 'masto.example', 'handle': 'bob', 'displayName': 'ボブのマストドン', 'serverName': 'マストドン'},
      ],
    })!;
    await pump(tester, [
      userProfileProvider.overrideWith((ref, k) async => const UserProfile(summary: user, description: 'Bluesky は https://bsky.app/profile/bob.bsky.social 、マストドンは @bob@masto.example')),
      rasqAccountPageApiProvider.overrideWithValue(RasqAccountPageApi(OrgateClient(baseUrl: Uri.parse('https://central.test')))),
      rasqSnsOwnerProvider.overrideWith((ref, key) async => owner),
    ]);
    expect(find.byKey(const ValueKey('accountPreview.rasq')), findsOneWidget);
    // D-789: サービスはアイコンの右下の印。名前は、ほかのサービスと見分けにくいときだけ(RASQ の印は見分けられる)。
    expect(find.descendant(of: find.byKey(const ValueKey('accountPreview.rasq')), matching: find.byType(RasqBrandIcon)), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('accountPreview.rasq')), matching: find.text('RASQ')), findsNothing);
    expect(find.byKey(const ValueKey('accountPreview.tile.mastodon:masto.example:bob')), findsOneWidget, reason: 'つないだもの(自己紹介と重なっても 1 つ)');
    expect(find.text('マストドン'), findsOneWidget, reason: 'サーバーのアイコンが取れないときは名前');
    expect(find.byKey(const ValueKey('accountPreview.tile.bluesky:bsky.social:bob.bsky.social')), findsOneWidget);
    expect(find.byKey(const ValueKey('accountPreview.tile.misskey:example.test:bob')), findsNothing, reason: '本人');
  });

  testWidgets('外部SNSのタイルにメタデータで補ったユーザーとサーバーのアイコンが出る', (tester) async {
    final serverIcon = Uri.parse('https://masto.example/server.png');
    final avatar = Uri.parse('https://masto.example/bob.png');
    final overrides = <Override>[
      serverInfoProvider.overrideWith((_, host) async =>
          host == 'masto.example' ? RasqServerInfo(host: host, name: 'Masto', iconUrl: serverIcon) : null),
      snsTileAvatarProvider.overrideWith((_, target) async =>
          target.host == 'masto.example' && target.handle == 'bob' ? avatar : null),
      userProfileProvider.overrideWith((_, _) async =>
          const UserProfile(summary: user, description: '@bob@masto.example')),
      rasqAccountPageApiProvider.overrideWithValue(null),
    ];
    await pump(tester, overrides);
    expect(find.byKey(const ValueKey('accountPreview.image.user.bob')), findsOneWidget);
    expect(find.byKey(const ValueKey('accountPreview.image.server.Masto')), findsOneWidget);

    await tester.pumpWidget(ProviderScope(
      overrides: overrides,
      child: const MaterialApp(home: Scaffold(body: RasqSnsTileChip(
        tile: RasqSnsTile(kind: 'mastodon', instance: 'masto.example', handle: 'bob'),
      ))),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Masto'), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is Image && w.image is NetworkImage &&
        (w.image as NetworkImage).url == serverIcon.toString()), findsOneWidget);
  });

  testWidgets('何も無ければ、その旨', (tester) async {
    await pump(tester, [
      userProfileProvider.overrideWith((ref, k) async => const UserProfile(summary: user, description: 'ねこ')),
      rasqAccountPageApiProvider.overrideWithValue(null),
    ]);
    expect(find.byKey(const ValueKey('accountPreview.empty')), findsOneWidget);
  });

  testWidgets('長押しで出るプロフィールプレビューから、ユーザーとサーバーの画像を拡大できる', (tester) async {
    final avatar = Uri.parse('https://example.test/avatar.png');
    final icon = Uri.parse('https://example.test/server.png');
    final imageUser = UserSummary(id: user.id, account: bob, displayName: user.displayName, avatarUrl: avatar);
    final manager = OverlayManager();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        overlayManagerProvider.overrideWithValue(manager),
        serverInfoProvider.overrideWith((_, host) async => RasqServerInfo(host: host, name: 'Example', iconUrl: icon)),
        userProfileProvider.overrideWith((_, _) async => UserProfile(summary: imageUser)),
        rasqAccountPageApiProvider.overrideWithValue(null),
      ],
      child: MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: OverlayHost(
          manager: manager,
          child: Scaffold(body: Consumer(builder: (context, ref, _) => RasqPostTile(
            author: imageUser,
            createdAt: DateTime(2026, 11, 30),
            content: const Text('こんにちは'),
            onAuthorLongPress: (anchor) => showAccountPreview(ref, imageUser, anchor: anchor),
          ))),
        ),
      ),
    ));
    await tester.longPress(find.byKey(const ValueKey('post.avatar')));
    await tester.pumpAndSettle();
    for (final key in ['accountPreview.image.user.ボブ', 'accountPreview.image.server.Example']) {
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
      expect(manager.contains('accountPreview.image'), isTrue);
      expect(find.byType(InteractiveViewer), findsOneWidget);
      manager.close('accountPreview.image');
      await tester.pumpAndSettle();
      expect(manager.contains('accountPreview'), isTrue);
    }
  });

  testWidgets('投稿のアイコンの長押しで、アイコンの枠を渡す', (tester) async {
    Rect? got;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: RasqPostTile(author: user, createdAt: DateTime(2026, 11, 30), content: const Text('こんにちは'), onAuthorLongPress: (r) => got = r))));
    await tester.longPress(find.byKey(const ValueKey('post.avatar')));
    expect(got, isNotNull);
    expect(got!.width, greaterThan(0));
  });
}
