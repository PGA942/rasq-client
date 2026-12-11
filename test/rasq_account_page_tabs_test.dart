import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/backend/orgate_client.dart';
import 'package:rasq_client/backend/rasq_account_page_api.dart';
import 'package:rasq_client/features/profile/rasq_account_page_screen.dart';
import 'package:rasq_client/features/users/profile_image_viewer.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

/// RASQ アカウントページ (D-878): タブを SNS のユーザーページと揃える・返信 / 引用 / メディアに連動投稿も入れる・
/// アイコン / ヘッダーで全画面・「…」のメニューを SNS のユーザーページと同じ並びに。
void main() {
  const author = {'id': 'acc-1', 'handle': 'taro', 'displayName': 'タロ'};
  Map<String, Object?> rasq(String id, String body, {bool reply = false, Map<String, Object?>? quote, List<Object> images = const []}) =>
      {'id': id, 'author': author, 'body': body, 'images': images, 'createdAt': '2026-12-0${id.length}T00:00:00Z', 'isReply': reply, if (reply) 'replyTo': 'x', 'quote': ?quote, if (quote != null) 'isQuote': true};
  Map<String, Object?> sns(String id, String body, {String? replyToId, Map<String, Object?>? quote, List<Object> media = const []}) => {
        'accountKey': 'misskey:example.test:taro',
        'kind': 'misskey',
        'instance': 'example.test',
        'createdAt': '2026-12-01T00:00:00Z',
        'post': {'id': id, 'author': {'id': 'u-taro', 'handle': 'taro', 'displayName': 'タロ'}, 'body': body, 'replyToId': ?replyToId, 'quote': ?quote, 'media': media, 'createdAt': '2026-12-01T00:00:00Z'},
      };

  final posts = RasqPostList(
    limit: 3,
    source: 'rasq',
    posts: [
      RasqAccountPost.fromJson(rasq('r1', 'RASQ のふつうの投稿')),
      RasqAccountPost.fromJson(rasq('r22', 'RASQ の返信', reply: true)),
      RasqAccountPost.fromJson(rasq('r333', 'RASQ の引用', quote: rasq('q', '引用元'))),
      RasqAccountPost.fromJson(rasq('r4444', 'RASQ の写真', images: [{'id': 'i1', 'url': 'https://central.test/api/v1/post-images/i1', 'type': 'image'}])),
    ],
    snsPosts: [
      RasqSnsPost.fromJson(sns('s1', 'Misskey のふつうのノート')),
      RasqSnsPost.fromJson(sns('s2', 'Misskey の返信', replyToId: 'n0')),
      RasqSnsPost.fromJson(sns('s3', 'Misskey の引用', quote: {'id': 'n9', 'author': {'id': 'u-x', 'handle': 'x', 'displayName': 'X'}, 'body': '元のノート'})),
      RasqSnsPost.fromJson(sns('s4', 'Misskey の写真', media: [{'id': 'm1', 'type': 'image', 'url': 'https://example.test/m1.png'}])),
    ],
  );

  test('タブの振り分け: 投稿 = 返信でも引用でもないもの、返信 / 引用 / メディアは RASQ の投稿と連動投稿の両方', () {
    final entries = rasqPageEntries(posts);
    List<String> tab(UserPostsFilter f) => [for (final e in entries) if (e.inTab(f)) e.post.body];
    expect(tab(UserPostsFilter.posts), containsAll(['RASQ のふつうの投稿', 'RASQ の写真', 'Misskey のふつうのノート', 'Misskey の写真']));
    expect(tab(UserPostsFilter.posts), hasLength(4));
    expect(tab(UserPostsFilter.replies), unorderedEquals(['RASQ の返信', 'Misskey の返信']));
    expect(tab(UserPostsFilter.quotes), unorderedEquals(['RASQ の引用', 'Misskey の引用']));
    expect(tab(UserPostsFilter.media), unorderedEquals(['RASQ の写真', 'Misskey の写真']));
  });

  Future<ProviderContainer> pump(WidgetTester tester, {List<Map<String, Object?>> tiles = const []}) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final storage = MemorySessionStorage({
      SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key}),
    });
    final taro = Post(id: 'n1', account: fakeSession().account, author: const UserSummary(id: 'u-taro', account: AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'taro'), displayName: 'タロ'), createdAt: DateTime(2026, 12, 1), body: 'やあ');
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(storage),
        pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: (_) => [taro]))),
        centralBaseUrlProvider.overrideWithValue(Uri.parse('https://central.test')),
        centralClientProvider.overrideWithValue(null),
        orgateBaseUrlProvider.overrideWithValue(null),
        rasqAccountPageProvider('taro').overrideWith((_) async => (
          profile: RasqPublicProfile.fromJson({
            'id': 'a',
            'handle': 'taro',
            'displayName': 'タロ',
            'avatarUrl': 'https://central.test/a.png',
            'bannerUrl': 'https://central.test/b.png',
            'snsAccounts': tiles,
          }),
          posts: posts,
        )),
      ],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
    final c = ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
    c.read(routerProvider).push(Routes.rasqAccount('taro'));
    await tester.pumpAndSettle();
    return c;
  }

  Finder tab(String label) => find.descendant(of: find.byType(TabBar), matching: find.text(label));

  testWidgets('タブは SNS のユーザーページと同じ部品: 返信のタブに連動投稿も出る。選んでいるタブを押し直すと表示の FOW', (tester) async {
    await pump(tester);
    for (final label in ['投稿', '返信', '引用', 'メディア', 'ページ', 'リスト']) {
      expect(tab(label), findsOneWidget, reason: label);
    }
    await tester.tap(tab('返信'));
    await tester.pumpAndSettle();
    final list = find.byKey(const ValueKey('rasqPage.posts.replies'));
    expect(find.descendant(of: list, matching: find.text('RASQ の返信')), findsOneWidget);
    expect(find.descendant(of: list, matching: find.text('Misskey の返信')), findsOneWidget);
    expect(find.descendant(of: list, matching: find.text('RASQ のふつうの投稿')), findsNothing);
    // 押し直すと、SNS のユーザーページと同じ並べ替え・絞り込みの FOW。検索がすぐ効く。
    await tester.tap(tab('返信'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('user.tabView.panel')), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('user.tabView.search')), 'Misskey');
    await tester.pumpAndSettle();
    expect(find.descendant(of: list, matching: find.text('RASQ の返信')), findsNothing);
    expect(find.descendant(of: list, matching: find.text('Misskey の返信')), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 16));
  });

  testWidgets('アイコン(下のほうも)とヘッダーを押すと全画面', (tester) async {
    final c = await pump(tester);
    final avatar = find.byKey(const ValueKey('rasqPage.avatar'));
    // バナーからはみ出している下のほう。
    await tester.tapAt(tester.getBottomLeft(avatar) + const Offset(36, -8));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileImageViewerScreen), findsOneWidget);
    c.read(routerProvider).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('rasqPage.banner')));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileImageViewerScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 16));
  });

  testWidgets('「…」: SNS のユーザーページと同じ並び。リストなどは、つないでいて自分のアカウントで届く SNS アカウントへ', (tester) async {
    final c = await pump(tester, tiles: [
      {'kind': 'misskey', 'instance': 'example.test', 'handle': 'taro', 'displayName': 'タロ'},
    ]);
    await tester.tap(find.byKey(const ValueKey('rasqPage.more')));
    await tester.pumpAndSettle();
    final labels = [
      for (var i = 0; find.byKey(ValueKey('dropdown.rasqPage.menu.$i')).evaluate().isNotEmpty; i++)
        tester.widget<Text>(find.descendant(of: find.byKey(ValueKey('dropdown.rasqPage.menu.$i')), matching: find.byType(Text)).first).data,
    ];
    // リンクの送り方は入れ子にせず 1 段に (D-897)。
    expect(labels, ['リンクをコピー', 'DM で送る', '投稿に貼る', 'Webブラウザで開く', 'リストに追加', '他のアプリで共有', 'サーバー情報', 'ミュート', 'ブロック', '報告']);
    await tester.tap(find.text('リストに追加'));
    await tester.pumpAndSettle();
    // その人をそのサーバーで引いてから、SNS のリストを選ぶ。
    await tester.tap(find.text('Fediverse Banner'));
    await tester.pumpAndSettle();
    final registry = c.read(pluginRegistryProvider);
    final session = registry.session(fakeSession()) as FakeSnsSession;
    expect(session.listAdds, ['l1:u-taro']);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 16));
  });
}
