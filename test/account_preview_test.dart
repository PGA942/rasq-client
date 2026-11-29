import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/backend/orgate_client.dart';
import 'package:rasq_client/backend/rasq_account_page_api.dart';
import 'package:rasq_client/features/profile/account_preview_fow.dart';
import 'package:rasq_client/features/users/user_providers.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';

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
    expect(find.descendant(of: find.byKey(const ValueKey('accountPreview.rasq')), matching: find.text('RASQ')), findsOneWidget);
    expect(find.byKey(const ValueKey('accountPreview.tile.mastodon:masto.example:bob')), findsOneWidget, reason: 'つないだもの(自己紹介と重なっても 1 つ)');
    expect(find.text('マストドン'), findsOneWidget, reason: 'サーバーの名前');
    expect(find.byKey(const ValueKey('accountPreview.tile.bluesky:bsky.social:bob.bsky.social')), findsOneWidget);
    expect(find.byKey(const ValueKey('accountPreview.tile.misskey:example.test:bob')), findsNothing, reason: '本人');
  });

  testWidgets('何も無ければ、その旨', (tester) async {
    await pump(tester, [
      userProfileProvider.overrideWith((ref, k) async => const UserProfile(summary: user, description: 'ねこ')),
      rasqAccountPageApiProvider.overrideWithValue(null),
    ]);
    expect(find.byKey(const ValueKey('accountPreview.empty')), findsOneWidget);
  });

  testWidgets('投稿のアイコンの長押しで、アイコンの枠を渡す', (tester) async {
    Rect? got;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: RasqPostTile(author: user, createdAt: DateTime(2026, 11, 30), content: const Text('こんにちは'), onAuthorLongPress: (r) => got = r))));
    await tester.longPress(find.byKey(const ValueKey('post.avatar')));
    expect(got, isNotNull);
    expect(got!.width, greaterThan(0));
  });
}
