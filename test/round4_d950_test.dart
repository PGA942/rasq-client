import 'package:flutter/material.dart' hide Page;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/backend/rasq_account_page_api.dart';
import 'package:rasq_client/features/lists/lists_screens.dart';
import 'package:rasq_client/features/plugins/slot_plugins.dart';
import 'package:rasq_client/features/profile/account_preview_fow.dart';
import 'package:rasq_client/features/users/known_followers.dart';
import 'package:rasq_client/features/users/user_providers.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';
import 'package:rasq_models/rasq_models.dart';

import 'support/fake_slot_runtime.dart';

/// `sns.knownFollowers` を持つ SNS (D-956)。[supported] = false なら口が無い SNS(自分で数える)。
class _KnownSession extends SnsSessionBase {
  _KnownSession({required this.supported});
  final bool supported;
  int followerCalls = 0;
  static const _acc = AccountId(kind: SnsKind.mastodon, instance: 'masto.example', handle: 'me');
  UserSummary _u(String id) => UserSummary(id: id, account: _acc, displayName: id.toUpperCase());
  @override
  AccountId get account => _acc;
  @override
  String get pluginId => 'fake';
  @override
  Future<UserSummary> me() async => _u('me');
  @override
  Future<KnownFollowersPage> knownFollowers(String id, {int limit = 20}) async {
    if (!supported) throw UnsupportedError('no');
    return KnownFollowersPage(users: [_u('alice'), _u('bob')], total: 12);
  }
  @override
  Future<Page<UserSummary>> following(String id, {String? cursor, int limit = 20}) async => Page(items: [_u('alice'), _u('carol')]);
  @override
  Future<Page<UserSummary>> followers(String id, {String? cursor, int limit = 20}) async {
    followerCalls++;
    return Page(items: [_u('carol'), _u('dave')]);
  }
}

// テスト前の微調整 4 回目 (D-950〜D-955)。
void main() {
  final ja = lookupAppLocalizations(const Locale('ja'));
  const bob = AccountId(kind: SnsKind.mastodon, instance: 'masto.example', handle: 'bob');
  const user = UserSummary(id: 'bob', account: bob, displayName: 'ボブ');

  Widget app(Widget child, {List overrides = const []}) => ProviderScope(
        overrides: [...overrides.cast()],
        child: MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: child),
        ),
      );

  test('D-950: 「〇〇さんと〇〇さん、他 N 人以上にフォローされています」の文面(名前は 2 人まで)', () {
    final a = (name: 'アリス', avatarUrl: null);
    final b = (name: 'ボブ', avatarUrl: null);
    expect(knownFollowersText(ja, const [], 0), '');
    expect(knownFollowersText(ja, [a], 1), contains('アリス'));
    final two = knownFollowersText(ja, [a, b], 2);
    expect(two, allOf(contains('アリス'), contains('ボブ')));
    final many = knownFollowersText(ja, [a, b], 7);
    expect(many, allOf(contains('アリス'), contains('ボブ'), contains('5')));
  });

  testWidgets('D-950: 重なりが 0 人なら行は出ない、いれば顔と文面', (tester) async {
    await tester.pumpWidget(app(const KnownFollowersView(known: (users: [], total: 0))));
    expect(find.byKey(const ValueKey('user.knownFollowers')), findsNothing);
    var tapped = false;
    await tester.pumpWidget(app(KnownFollowersView(
      known: (users: [(name: 'アリス', avatarUrl: null), (name: 'ボブ', avatarUrl: null), (name: 'キャロル', avatarUrl: null)], total: 3),
      onTap: () => tapped = true,
    )));
    expect(find.byKey(const ValueKey('user.knownFollowers.text')), findsOneWidget);
    expect(find.textContaining('アリス'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('user.knownFollowers')));
    expect(tapped, isTrue);
  });

  testWidgets('D-953: SNS のリストの見出しは RASQ リストと同じ並び(角丸のアイコン・名前・「Mastodon リスト」・作った人・人数)', (tester) async {
    await tester.pumpWidget(app(const SnsListProfileHeader(
      listId: 'l1',
      kind: SnsKind.mastodon,
      memberCount: 4,
      info: UserListInfo(id: 'l1', name: '猫の人たち', owner: user, description: '猫の写真を上げる人'),
    )));
    expect(find.byKey(const ValueKey('list.header.icon')), findsOneWidget);
    expect(find.text('猫の人たち'), findsOneWidget);
    expect(find.text('Mastodon リスト'), findsOneWidget);
    expect(find.byKey(const ValueKey('list.header.owner')), findsOneWidget);
    expect(find.text('猫の写真を上げる人'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('list.header.meta')), matching: find.textContaining('4')), findsOneWidget);
  });

  testWidgets('D-954: アイコン長押しの FOW に user.action のプラグインのボタン、押すとその人を渡して呼ぶ', (tester) async {
    final manifest = <String, Object?>{
      'id': 't.note', 'name': 'メモ', 'version': '0.1.0', 'kind': 'action',
      'slots': ['user.action'], 'permissions': ['fow.widget'],
      'actions': [
        {'id': 'memo', 'label': 'メモを書く', 'icon': 'edit_note', 'slot': 'user.action'},
        {'id': 'other', 'label': '投稿のボタン'},
      ],
    };
    final rt = FakeSlotRuntime(manifest: manifest, handler: (self, fn, args) => fn == 'user.action' ? {'result': {'message': 'メモしました'}} : {});
    final plugin = SlotPlugin(manifest: SlotManifest.fromJson(manifest), source: 'store:t.note@0.1.0', runtime: rt);
    await tester.pumpWidget(app(const AccountPreviewBody(user: user), overrides: [
      sessionStorageProvider.overrideWithValue(MemorySessionStorage()),
      activeSlotPluginsProvider.overrideWithValue([plugin]),
      userProfileProvider.overrideWith((ref, k) async => const UserProfile(summary: user)),
      rasqAccountPageApiProvider.overrideWithValue(null),
    ]));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('accountPreview.plugins')), findsOneWidget);
    expect(find.text('投稿のボタン'), findsNothing, reason: 'post.action の宣言は出さない');
    await tester.tap(find.byKey(const ValueKey('accountPreview.plugin.t.note.memo')));
    await tester.pumpAndSettle();
    final call = rt.calls.where((c) => c.$1 == 'user.action').single.$2;
    expect(call['actionId'], 'memo');
    expect((call['user'] as Map)['handle'], 'bob');
    expect((call['account'] as Map)['instance'], 'masto.example');
  });

  test('D-956: SNS の knownFollowers があればそれ(数は SNS の total)、無ければ自分のフォローとの重なり', () async {
    for (final supported in [true, false]) {
      final s = _KnownSession(supported: supported);
      final c = ProviderContainer(overrides: [sessionForAccountProvider.overrideWith((ref, a) => s)]);
      addTearDown(c.dispose);
      final r = await c.read(knownFollowersProvider((userId: 'x', account: 'a')).future);
      if (supported) {
        expect([for (final u in r.users) u.name], ['ALICE', 'BOB']);
        expect(r.total, 12);
        expect(s.followerCalls, 0, reason: 'フォロワーを読みに行かない');
      } else {
        expect([for (final u in r.users) u.name], ['CAROL']);
        expect(r.total, 1);
      }
    }
  });
}
