import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/backend/orgate_client.dart';
import 'package:rasq_client/backend/rasq_account_page_api.dart';
import 'package:rasq_client/features/profile/account_preview_fow.dart';
import 'package:rasq_client/features/users/user_providers.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_models/rasq_models.dart';

/// D-931: RASQ アカウントの人(RASQ の投稿の作者)のアイコンの長押し。前は SNS のプロフィールを取りに行って失敗していた。
/// RASQ アカウントのページ(公開プロフィール)から、RASQ のカードと出している SNS アカウント。
void main() {
  testWidgets('RASQ アカウントのプレビュー: RASQ のカード + SNS のタイル、SNS には問い合わせない', (tester) async {
    const author = UserSummary(id: 'rasq:acc-2', account: AccountId(kind: SnsKind.other, instance: rasqPostInstance, handle: 'hanako'), displayName: 'ハナコ');
    var snsAsked = 0;
    final page = RasqPublicProfile.fromJson({
      'id': 'acc-2', 'handle': 'hanako', 'displayName': 'ハナコ',
      'snsAccounts': [
        {'accountKey': 'mastodon:mstdn.example:hanako', 'kind': 'mastodon', 'instance': 'mstdn.example', 'handle': 'hanako', 'displayName': 'ハナコ', 'serverName': 'Mstdn', 'visible': true},
      ],
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [
        userProfileProvider.overrideWith((ref, k) async {
          snsAsked++;
          throw StateError('not logged in');
        }),
        rasqAccountPageApiProvider.overrideWithValue(RasqAccountPageApi(OrgateClient(baseUrl: Uri.parse('https://central.test')))),
        rasqAccountPageProvider.overrideWith((ref, handle) async => (profile: page, posts: const RasqPostList(posts: [], limit: 3, source: 'rasq'))),
      ],
      child: MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: AccountPreviewBody(user: author)),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('accountPreview.rasq')), findsOneWidget);
    expect(find.byKey(const ValueKey('accountPreview.tile.mastodon:mstdn.example:hanako')), findsOneWidget);
    expect(find.byKey(const ValueKey('accountPreview.empty')), findsNothing);
    expect(snsAsked, 0);
  });
}
