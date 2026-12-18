import 'dart:convert';

import 'package:flutter/material.dart' hide Page;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/features/dm/dm_room_screen.dart';
import 'package:rasq_client/features/home/post_row.dart';
import 'package:rasq_client/features/nodeprog/tl_components.dart' show TlDisplayMode;
import 'package:rasq_client/features/settings/settings_dsl.dart' show settingsAreaProvider;
import 'package:rasq_client/features/trend/tendency_controls.dart';
import 'package:rasq_client/features/trend/tendency_profile.dart';
import 'package:rasq_client/features/users/user_page_screen.dart';
import 'package:rasq_client/features/users/user_tab_view.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart' show FowFooter, TetheredPanel, isFrontmostFowPanel;
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

/// D-514: ユーザーページの選んでいるタブをもう一度押すと、並べ替え・絞り込みのパネル(D-521 でフッター付きのふつうの FOW)
/// (検索 / 指向性・刺激性 / 表示 / 並べ替え)。一覧が下へ進んでいれば、まずいちばん上へ。
void main() {
  const acc = AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'tester');
  const alice = UserSummary(id: 'u-alice', account: AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'alice'), displayName: 'アリス');
  const bob = UserSummary(id: 'u-bob', account: AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'bob'), displayName: 'ボブ');
  Post post(String id, String body, {int day = 1, Map<String, int> reactions = const {}, UserSummary? repostedBy, Post? quote, List<MediaItem> media = const []}) =>
      Post(id: id, account: acc, author: alice, createdAt: DateTime(2026, 10, day), body: body, reactions: reactions, repostedBy: repostedBy, quote: quote, media: media);

  final curry = post('a1', '今日の晩ごはんはカレー', day: 4, reactions: {'👍': 1});
  final angry = post('a2', 'ふざけるな、許せない。むかつく', day: 3, reactions: {'👍': 5});
  final renote = post('a3', 'リノートされた投稿', day: 2, repostedBy: bob);
  final rocket = post('a4', 'ロケットの打ち上げを見た', day: 1, reactions: {'👍': 2});
  final quote = post('a5', '', quote: post('q', '引用元'));

  group('applyUserTabView (純関数)', () {
    test('ピン数、関連する前後の投稿、添付メディアの形式で絞り込める', () {
      final topic = post('topic', '望遠鏡で土星の環を観測した');
      final related = post('related', topic.body, repostedBy: bob);
      final quoted = post('quoted', '', quote: post('original', topic.body));
      final unrelated = post('unrelated', 'カレーを作った', repostedBy: bob);
      final plain = post('plain', '明日は雨です');
      expect(
        applyUserTabView([topic, related, quoted, unrelated, plain], const UserTabView(relatedRenotes: true, relatedQuotes: true)),
        [topic, related, quoted, plain],
      );
      final pdf = post('pdf', '', media: [MediaItem(id: 'pdf', type: MediaType.file, url: Uri.parse('https://example.test/paper.pdf'))]);
      final audio = post('audio', '', media: [MediaItem(id: 'audio', type: MediaType.file, url: Uri.parse('https://example.test/song'), mimeType: 'audio/mpeg')]);
      const view = UserTabView(pinLimit: 1, relatedQuotes: true, media: {UserTabMedia.longMedia, UserTabMedia.audio});
      expect(view.visiblePins([topic, plain]), [topic]);
      expect(applyUserTabView([plain, pdf, audio], view), [pdf, audio]);
      expect(UserTabView.fromJson(jsonDecode(jsonEncode(view.toJson()))), view);
    });

    test('チップで出さない / 絞り込まないにしても前の選び方を覚えている。見え方が既定なら既定 (D-877)', () {
      const hidden = UserTabView(renotes: false, relatedRenotes: true, media: {UserTabMedia.image}, mediaOff: true);
      expect(UserTabView.fromJson(jsonDecode(jsonEncode(hidden.toJson()))), hidden);
      expect(hidden.filtersMedia, isFalse);
      expect(const UserTabView(media: {UserTabMedia.image}, mediaOff: true).isDefault, isTrue, reason: '絞り込まないなら覚えている種類は見ない');
      expect(const UserTabView(pinned: false, pinLimit: 3).isDefault, isFalse);
      final img = post('img', '', media: [MediaItem(id: 'i', type: MediaType.image, url: Uri.parse('https://example.test/a.png'))]);
      final text = post('text', '文だけ');
      expect(applyUserTabView([img, text], hidden.copyWith(renotes: true)), [img, text]);
      expect(applyUserTabView([img, text], hidden.copyWith(mediaOff: false)), [img]);
    });

    test('ピン留め: 読めるものだけ / 制限の無いものだけ / 数 (D-877)', () {
      final hello = post('p1', 'はじめまして。写真と旅行の話をします');
      final keybase = post('p2', 'Verifying myself: I am alice on Keybase.io. abcdefghijklmnopqrstuvwxyz0123456789 / https://keybase.io/alice/sigs/xyz');
      final code = post('p3', '```\nflutter run --release\n```');
      final fingerprint = post('p4', 'openpgp4fpr:0123456789ABCDEF0123456789ABCDEF01234567');
      final token = post('p5', 'ZXhhbXBsZS10b2tlbi1mb3ItcmFzcS10ZXN0LTEyMzQ1Ng==');
      final cw = Post(id: 'p6', account: acc, author: alice, createdAt: DateTime(2026, 10, 1), body: 'ネタバレ', contentWarning: '映画');
      final followers = Post(id: 'p7', account: acc, author: alice, createdAt: DateTime(2026, 10, 1), body: 'フォロワーだけ', visibility: 'followers');
      final sensitive = post('p8', '写真', media: [MediaItem(id: 's', type: MediaType.image, url: Uri.parse('https://example.test/s.png'), sensitive: true)]);
      final pins = [hello, keybase, code, fingerprint, token, cw, followers, sensitive];
      expect([for (final p in pins) if (isReadablePin(p)) p.id], ['p1', 'p6', 'p7', 'p8']);
      expect([for (final p in pins) if (isPlainPin(p)) p.id], ['p1', 'p2', 'p3', 'p4', 'p5']);
      expect(const UserTabView(pinReadable: true, pinPlain: true).visiblePins(pins), [hello]);
      expect(const UserTabView(pinReadable: true, pinLimit: 2).visiblePins(pins).map((p) => p.id), ['p1', 'p6']);
      expect(const UserTabView(pinned: false, pinReadable: true).visiblePins(pins), isEmpty);
    });

    final posts = [curry, angry, renote, rocket, quote];
    List<String> ids(List<Post> ps) => [for (final p in ps) p.id];

    test('既定は SNS の並びのまま全部', () {
      expect(ids(applyUserTabView(posts, UserTabView.defaults)), ['a1', 'a2', 'a3', 'a4', 'a5']);
      expect(UserTabView.defaults.isDefault, isTrue);
    });

    test('並べ替え: 古い順 / リアクション数(同じなら元の順)/ 傾向に合う順', () {
      expect(ids(applyUserTabView(posts, const UserTabView(sort: UserTabSort.oldest))), ['a5', 'a4', 'a3', 'a2', 'a1']);
      expect(ids(applyUserTabView(posts, const UserTabView(sort: UserTabSort.reactions))), ['a2', 'a4', 'a1', 'a3', 'a5']);
      // 好きなジャンル「ロケット」に近いものが上。
      final base = const TendencyProfile(genres: ['ロケット'], stimulus: {});
      expect(applyUserTabView(posts, const UserTabView(sort: UserTabSort.tendency), base: base).first.id, 'a4');
    });

    test('表示: リノート / 引用ノートを隠す', () {
      expect(ids(applyUserTabView(posts, const UserTabView(renotes: false))), ['a1', 'a2', 'a4', 'a5']);
      expect(ids(applyUserTabView(posts, const UserTabView(quotes: false))), ['a1', 'a2', 'a3', 'a4']);
    });

    test('検索: 空白で区切った語を全部含む(引用の本文も見る)', () {
      expect(ids(applyUserTabView(posts, UserTabView.defaults, query: 'カレー')), ['a1']);
      expect(ids(applyUserTabView(posts, UserTabView.defaults, query: '引用元')), ['a5']);
      expect(ids(applyUserTabView(posts, UserTabView.defaults, query: 'ロケット 見た')), ['a4']);
      expect(applyUserTabView(posts, UserTabView.defaults, query: 'ロケット カレー'), isEmpty);
    });

    test('刺激性: 上限を超えたぶんの合計が TL と同じ境目以上なら隠す (D-518) / 指向性: 好きなジャンルから外れたものを隠す', () {
      // トレンドと同じ基準: 少し超えただけでは隠さない(D-514 では 1 つでも超えたら隠していた)。
      expect(tendencyScorer.stimulusPenaltyOf(angry, const TendencyProfile(stimulus: {'anger': 0.3})), allOf(greaterThan(0), lessThan(tendencyStimulusHideAt)));
      expect(ids(applyUserTabView(posts, const UserTabView(stimulus: {'anger': 0.3}))), ['a1', 'a2', 'a3', 'a4', 'a5']);
      expect(ids(applyUserTabView(posts, const UserTabView(stimulus: {'anger': 0.0}))), ['a1', 'a3', 'a4', 'a5']);
      const base = TendencyProfile(genres: ['ロケット'], stimulus: {});
      expect(ids(applyUserTabView(posts, const UserTabView(directionality: 0), base: base)), ['a4']);
      // 好きなジャンルが無ければ指向性では落とさない。
      expect(applyUserTabView(posts, const UserTabView(directionality: 0), base: const TendencyProfile(stimulus: {})), hasLength(5));
    });

    test('保存の形: 既定の欄は書かない / 往復で同じ', () {
      expect(UserTabView.defaults.toJson(), isEmpty);
      const v = UserTabView(sort: UserTabSort.reactions, renotes: false, digest: true, directionality: 0.3, stimulus: {'anger': 0.4, 'joy': 1.0});
      expect(UserTabView.fromJson(jsonDecode(jsonEncode(v.toJson()))), v);
      expect(v.toJson()['stimulus'], {'anger': 0.4});
    });

    test('D-983: 表示モードも保存する(通常 TL は書かない)', () {
      const v = UserTabView(display: TlDisplayMode.users);
      expect(v.toJson(), {'display': 'users'});
      expect(UserTabView.fromJson(jsonDecode(jsonEncode(v.toJson()))), v);
      expect(v.isDefault, isFalse);
    });
  });

  group('ユーザーページ', () {
    late MemorySessionStorage storage;
    Future<ProviderContainer> pump(WidgetTester tester, {List<Post>? posts, int? pageSize}) async {
      // 縦に長め(ヘッダーの下に 4 件とも並ぶように)。
      tester.view.physicalSize = const Size(1080, 3600);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      storage = MemorySessionStorage({
        SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key}),
      });
      final all = posts ?? [curry, angry, renote, rocket];
      final registry = PluginRegistry()..register(FakeSnsPlugin(posts: (_) => all)..userPostsPageSize = pageSize);
      await tester.pumpWidget(ProviderScope(
        overrides: [sessionStorageProvider.overrideWithValue(storage), pluginRegistryProvider.overrideWithValue(registry)],
        child: const RasqApp(),
      ));
      await tester.pumpAndSettle();
      final c = ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
      c.read(routerProvider).push('/user/${alice.id}', extra: alice);
      await tester.pumpAndSettle();
      expect(find.byType(UserPageScreen), findsOneWidget);
      return c;
    }

    testWidgets('下まで来たら続きを読む(30 件より先も)。右端につまめるバー', (tester) async {
      final many = [
        for (var i = 0; i < 70; i++) Post(id: 'm$i', account: fakeSession().account, author: alice, createdAt: DateTime.utc(2026, 11, 23).subtract(Duration(minutes: i)), body: 'たくさん $i'),
      ];
      await pump(tester, posts: many, pageSize: 30);
      final list = find.byKey(const ValueKey('user.posts.posts'));
      expect(find.descendant(of: find.byType(UserPageScreen), matching: find.byType(RasqSlideBar)), findsWidgets);
      expect(find.text('たくさん 45'), findsNothing);
      // 下まで送る。
      for (var i = 0; i < 40 && find.text('たくさん 69').evaluate().isEmpty; i++) {
        await tester.drag(list, const Offset(0, -1500));
        await tester.pumpAndSettle();
      }
      expect(find.text('たくさん 69'), findsOneWidget, reason: '3 ページ目まで読めた');
    });

    testWidgets('ユーザーのページ: DM のボタンと、メニューの「DM を送る」「リストに追加」(対応していないアンテナ / リノートのミュートは出さない)', (tester) async {
      await pump(tester);
      // DM はフォローの横の丸いボタン (D-902、前はヘッダー)。
      expect(find.byKey(const ValueKey('profile.dm')), findsOneWidget);
      expect(find.byKey(const ValueKey('user.dm')), findsNothing);
      await tester.tap(find.byTooltip('メニュー').last);
      await tester.pumpAndSettle();
      expect(find.text('DM を送る'), findsOneWidget);
      expect(find.text('リストに追加'), findsOneWidget);
      expect(find.text('アンテナに追加'), findsNothing);
      expect(find.text('リノートをミュート'), findsNothing);
      await tester.tap(find.text('DM を送る'));
      await tester.pumpAndSettle();
      expect(find.byType(DmRoomScreen), findsOneWidget);
    });

    final panel = find.byKey(const ValueKey('user.tabView.panel'));
    Finder tab(String label) => find.descendant(of: find.byType(TabBar), matching: find.text(label));
    List<String> shownBodies(WidgetTester tester) => [for (final r in tester.widgetList<PostRow>(find.byType(PostRow))) r.post.body];

    testWidgets('選んでいるタブを押すとフッター付きの FOW (D-521)、別のタブを押すと切り替えるだけ。タブ / 閉じるで閉じる', (tester) async {
      await pump(tester);
      await tester.tap(tab('返信'));
      await tester.pumpAndSettle();
      expect(panel, findsNothing, reason: '選んでいないタブは切り替えるだけ');
      expect(find.text('投稿はありません'), findsOneWidget);

      await tester.tap(tab('ノート'));
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
      await tester.tap(tab('ノート'));
      await tester.pumpAndSettle();
      expect(panel, findsOneWidget);
      expect(find.text('ノートの表示'), findsOneWidget);
      expect(find.byKey(const ValueKey('user.tabView.search')), findsOneWidget);
      expect(find.byKey(const ValueKey('user.tabView.radar')), findsOneWidget);
      expect(find.byKey(const ValueKey('user.tabView.sort.reactions')), findsOneWidget);
      expect(find.byKey(const ValueKey('user.tabView.digest')), findsOneWidget);
      expect(find.byKey(const ValueKey('user.tabView.pinned')), findsNothing, reason: 'ピン留めの無い人');
      expect(find.text('4 件中 4 件'), findsOneWidget);
      // D-521: タブにつながらない、ふつうの FOW(見出し + ハンドル、カラムの下にドック)。
      expect(find.byType(TetheredPanel), findsNothing);
      final fow = find.ancestor(of: panel, matching: find.byWidgetPredicate(isFrontmostFowPanel));
      expect(fow, findsOneWidget);
      expect(find.descendant(of: fow, matching: find.byKey(const ValueKey('rasqOverlay.fow.header'))), findsOneWidget);
      expect(find.descendant(of: fow, matching: find.byKey(const ValueKey('rasqOverlay.fow.handle.top'))), findsOneWidget);
      final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
      expect(tester.getRect(fow).bottom, greaterThan(screen.height - 120), reason: '下にドック');
      // D-517: 下は FOW の標準のフッター(件数だけ)。パネルの下の辺。
      final footer = find.descendant(of: fow, matching: find.byType(FowFooter));
      expect(footer, findsOneWidget);
      expect(tester.getRect(footer).bottom, closeTo(tester.getRect(fow).bottom, 1));
      expect(find.descendant(of: footer, matching: find.byKey(const ValueKey('user.tabView.count'))), findsOneWidget);
      // D-557: 決定 / キャンセルは見出しに、リセットは検索欄の横。
      final header = find.descendant(of: fow, matching: find.byKey(const ValueKey('rasqOverlay.fow.header')));
      for (final k in ['user.tabView.cancel', 'user.tabView.confirm']) {
        expect(find.descendant(of: header, matching: find.byKey(ValueKey(k))), findsOneWidget, reason: k);
      }
      expect(find.descendant(of: footer, matching: find.byKey(const ValueKey('user.tabView.reset'))), findsNothing);
      final reset = tester.getRect(find.byKey(const ValueKey('user.tabView.reset')));
      final searchBox = tester.getRect(find.byKey(const ValueKey('user.tabView.search')));
      expect(reset.center.dy, closeTo(searchBox.center.dy, 4), reason: '検索欄と同じ行');
      expect(reset.left, greaterThanOrEqualTo(searchBox.right - 1));
      // D-518: 見た目は「このタイムラインから探す」と同じ並び(太い下線の節)、指向性 / 刺激性はトレンドと同じ部品。
      expect(find.descendant(of: panel, matching: find.byType(RasqSectionHeader)), findsNWidgets(4), reason: '並べ替え・表示・表示モード (D-983)・傾向');
      expect(find.descendant(of: panel, matching: find.byType(TendencyControls)), findsOneWidget);
      // スマホの幅では縦に積む(レーダーは指向性の下)。
      expect(find.byKey(const ValueKey('user.tabView.tendency.stacked')), findsOneWidget);
      expect(tester.getTopLeft(find.byKey(const ValueKey('user.tabView.tendency.stimulus'))).dy, greaterThan(tester.getBottomLeft(find.byKey(const ValueKey('user.tabView.tendency.directivity'))).dy - 1));

      await tester.tap(tab('ノート'));
      await tester.pumpAndSettle();
      expect(panel, findsNothing, reason: 'タブをもう一度押すと閉じる');

      await tester.tap(tab('ノート'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('user.tabView.confirm')));
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
    });

    testWidgets('広い画面ではパネルを広げ、指向性 / 刺激性を横に並べる (D-518)', (tester) async {
      await pump(tester);
      tester.view.physicalSize = const Size(1800, 2400);
      tester.view.devicePixelRatio = 2;
      await tester.pumpAndSettle();
      await tester.tap(tab('ノート'));
      await tester.pumpAndSettle();
      expect(panel, findsOneWidget);
      expect(find.byKey(const ValueKey('user.tabView.tendency.columns')), findsOneWidget);
      final dir = tester.getRect(find.byKey(const ValueKey('user.tabView.tendency.directivity')));
      final stim = tester.getRect(find.byKey(const ValueKey('user.tabView.tendency.stimulus')));
      expect(stim.top, dir.top);
      expect(stim.left, greaterThanOrEqualTo(dir.right - 1));
    });

    testWidgets('並べ替え・表示・検索がすぐ一覧に効き、タブの種類ごとに保存される。リセットで元へ', (tester) async {
      final c = await pump(tester);
      expect(shownBodies(tester), [curry.body, angry.body, renote.body, rocket.body]);
      await tester.tap(tab('ノート'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('user.tabView.sort.reactions')));
      await tester.pumpAndSettle();
      expect(shownBodies(tester), [angry.body, rocket.body, curry.body, renote.body]);

      // チップの ∨ 以外を押すと「出さない」(D-877)。
      await tester.tap(find.byKey(const ValueKey('user.tabView.renotes')));
      await tester.pumpAndSettle();
      expect(shownBodies(tester), [angry.body, rocket.body, curry.body]);
      expect(find.text('4 件中 3 件'), findsOneWidget);

      await tester.enterText(find.byKey(const ValueKey('user.tabView.search')), 'カレー');
      await tester.pumpAndSettle();
      expect(shownBodies(tester), [curry.body]);

      await tester.tap(find.byKey(const ValueKey('user.tabView.digest')));
      await tester.pumpAndSettle();
      expect(find.byType(PostRow), findsNothing);
      expect(find.byKey(ValueKey('user.digest.${curry.id}')), findsOneWidget);

      // 保存(KV userPageTabs.v1 のキー posts)。検索の語は保存しない。
      final saved = jsonDecode((await storage.read('userPageTabs.v1'))!) as Map;
      expect(saved['posts'], {'sort': 'reactions', 'renotes': false, 'digest': true});
      expect(jsonEncode(saved), isNot(contains('カレー')));

      await tester.tap(find.byKey(const ValueKey('user.tabView.confirm')));
      await tester.pumpAndSettle();
      // 変えているタブの印(名前の右肩の点)。
      expect(find.descendant(of: find.byType(TabBar), matching: find.byKey(const ValueKey('tab.dot'))), findsOneWidget);

      // 開き直す(別の人のページでも同じ = タブの種類ごと)。読み直しても効いている。
      c.read(routerProvider).pop();
      await tester.pumpAndSettle();
      c.invalidate(settingsAreaProvider('userPageTabs'));
      c.read(routerProvider).push('/user/${alice.id}', extra: alice);
      await tester.pumpAndSettle();
      expect(find.byType(PostRow), findsNothing, reason: 'ダイジェストのまま');
      final digestIds = [for (final w in tester.widgetList<InlinePostFrame>(find.byType(InlinePostFrame))) w.post.id];
      expect(digestIds, [angry.id, rocket.id, curry.id], reason: 'リアクション数の順、リノートなし(検索の語は消えている)');

      // リセット。
      await tester.tap(tab('ノート'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('user.tabView.reset')));
      await tester.pumpAndSettle();
      expect(shownBodies(tester), [curry.body, angry.body, renote.body, rocket.body]);
      final after = jsonDecode((await storage.read('userPageTabs.v1'))!) as Map;
      expect(after['posts'], isNull);
    });

    testWidgets('D-983: タブの表示モード(投稿した人 / 会話のまとまり)。ホームの TL のタブと同じ部品で並べ直す', (tester) async {
      await pump(tester);
      await tester.tap(tab('ノート'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('user.tabView.display.users')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('user.display.users')), findsOneWidget);
      expect(find.byType(PostRow), findsNothing);
      await tester.tap(find.byKey(const ValueKey('user.tabView.display.relational')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('user.display.relational')), findsOneWidget);
      final saved = jsonDecode((await storage.read('userPageTabs.v1'))!) as Map;
      expect(saved['posts'], {'display': 'relational'});
    });

    testWidgets('キャンセル(見出し / タブのもう一度のタップ)は開いたときの状態へ巻き戻す。決定はそのまま (D-557)', (tester) async {
      await pump(tester);
      final before = shownBodies(tester);
      await tester.tap(tab('ノート'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('user.tabView.sort.reactions')));
      await tester.enterText(find.byKey(const ValueKey('user.tabView.search')), 'カレー');
      await tester.pumpAndSettle();
      expect(shownBodies(tester), [curry.body], reason: '開いている間はすぐ効く');
      await tester.tap(find.byKey(const ValueKey('user.tabView.cancel')));
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
      expect(shownBodies(tester), before, reason: '並べ替えも検索の語も元どおり');
      expect(await storage.read('userPageTabs.v1'), anyOf(isNull, isNot(contains('reactions'))));

      // タブのもう一度のタップで閉じても巻き戻す。
      await tester.tap(tab('ノート'));
      await tester.pumpAndSettle();
      // チップの ∨ 以外を押すと「出さない」(D-877)。
      await tester.tap(find.byKey(const ValueKey('user.tabView.renotes')));
      await tester.pumpAndSettle();
      expect(shownBodies(tester), isNot(before));
      await tester.tap(tab('ノート'));
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
      expect(shownBodies(tester), before);

      // 決定はそのまま残る。検索欄の横のリセットは、既定に戻すだけで閉じない。
      await tester.tap(tab('ノート'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('user.tabView.sort.reactions')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('user.tabView.reset')));
      await tester.pumpAndSettle();
      expect(panel, findsOneWidget);
      expect(shownBodies(tester), before);
      await tester.tap(find.byKey(const ValueKey('user.tabView.sort.reactions')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('user.tabView.confirm')));
      await tester.pumpAndSettle();
      expect(shownBodies(tester), [angry.body, rocket.body, curry.body, renote.body]);
      final saved = jsonDecode((await storage.read('userPageTabs.v1'))!) as Map;
      expect(saved['posts'], {'sort': 'reactions'});
    });

    testWidgets('指向性 / 刺激性の欄に指を置いている間は、タブの横のスワイプと戻るジェスチャーを止める。レーダーで刺激性を絞る', (tester) async {
      await pump(tester);
      await tester.tap(tab('ノート'));
      await tester.pumpAndSettle();
      TabBarView view() => tester.widget<TabBarView>(find.byType(TabBarView));
      PopScope pop() => tester.widget<PopScope>(find.ancestor(of: find.byType(RasqCollapsibleTabScaffold), matching: find.byWidgetPredicate((w) => w is PopScope)).first);
      expect(view().physics, isNull);
      expect(pop().canPop, isTrue);

      final radar = find.byKey(const ValueKey('user.tabView.radar'));
      await tester.ensureVisible(radar);
      await tester.pumpAndSettle();
      final center = tester.getCenter(radar);
      // 怒り(真上から時計回りに 7 番目 = 真左)の軸を、中心まで(トレンドと同じ基準なので、ほぼ 0 まで絞ると隠れる)。
      final g = await tester.startGesture(center + const Offset(-40, 0));
      await tester.pump();
      expect(view().physics, isA<NeverScrollableScrollPhysics>(), reason: '触れている間はタブの横のスワイプを止める');
      expect(pop().canPop, isFalse, reason: '戻るジェスチャーも止める');
      await g.moveBy(const Offset(20, 0));
      await tester.pump();
      await g.moveBy(const Offset(20, 0));
      await tester.pump();
      await g.up();
      await tester.pumpAndSettle();
      expect(view().physics, isNull);
      expect(pop().canPop, isTrue);
      final saved = jsonDecode((await storage.read('userPageTabs.v1'))!) as Map;
      final cap = ((saved['posts'] as Map)['stimulus'] as Map)['anger'] as num;
      expect(cap, lessThan(0.15));
      expect(shownBodies(tester), isNot(contains(angry.body)), reason: '怒りの強い投稿を隠す');

      // スライダー(指向性)も同じ欄。
      final slider = find.descendant(of: find.byKey(const ValueKey('user.tabView.tendency.slider')), matching: find.byType(Slider));
      await tester.ensureVisible(slider);
      await tester.pumpAndSettle();
      final g2 = await tester.startGesture(tester.getCenter(slider));
      await tester.pump();
      expect(view().physics, isA<NeverScrollableScrollPhysics>());
      await g2.up();
      await tester.pumpAndSettle();
      expect(view().physics, isNull);
    });

    testWidgets('一覧が下へ進んでいれば、選んでいるタブのタップはまずいちばん上へ(パネルは開かない)', (tester) async {
      await pump(tester, posts: [for (var i = 0; i < 30; i++) post('m$i', '投稿 $i', day: 1)]);
      await tester.drag(find.byType(PostRow).first, const Offset(0, -1500));
      await tester.pumpAndSettle();
      final nested = tester.state<NestedScrollViewState>(find.byType(NestedScrollView));
      expect(nested.innerController.offset, greaterThan(0));
      final offset = nested.innerController.offset;
      await tester.longPress(tab('ノート'));
      await tester.pumpAndSettle();
      expect(panel, findsOneWidget);
      expect(nested.innerController.offset, closeTo(offset, 1));
      await tester.tap(find.byKey(const ValueKey('user.tabView.cancel')));
      await tester.pumpAndSettle();

      await tester.tap(tab('ノート'));
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
      expect(nested.innerController.offset, 0);

      await tester.tap(tab('ノート'));
      await tester.pumpAndSettle();
      expect(panel, findsOneWidget, reason: 'いちばん上ならパネル');
    });

    testWidgets('表示のチップ (D-877): ∨ 以外は前の選び方と出さないの切り替え、∨ は選ぶ。メディアは FOW で何種類でも', (tester) async {
      final img = post('m1', '写真の投稿', day: 5, media: [MediaItem(id: 'i', type: MediaType.image, url: Uri.parse('https://example.test/a.png'))]);
      final vid = post('m2', '動画の投稿', day: 5, media: [MediaItem(id: 'v', type: MediaType.video, url: Uri.parse('https://example.test/a.mp4'))]);
      await pump(tester, posts: [img, vid, curry, renote]);
      await tester.tap(tab('ノート'));
      await tester.pumpAndSettle();
      Finder chevron(String key) => find.descendant(of: find.byKey(ValueKey('user.tabView.$key')), matching: find.byKey(const ValueKey('filterChip.chevron')));

      // リノート: ∨ で「関連だけ」を選んでから、チップで出さない → もう一度で「関連だけ」に戻る。
      await tester.tap(chevron('renotes'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('dropdown.user.tabView.renotes.1')));
      await tester.pumpAndSettle();
      Future<UserTabView> saved() async => UserTabView.fromJson((jsonDecode((await storage.read('userPageTabs.v1')) ?? '{}') as Map)['posts']);
      expect((await saved()).relatedRenotes, isTrue);
      await tester.tap(find.byKey(const ValueKey('user.tabView.renotes')));
      await tester.pumpAndSettle();
      expect(await saved(), isA<UserTabView>().having((v) => v.renotes, 'renotes', isFalse).having((v) => v.relatedRenotes, 'related', isTrue));
      expect(shownBodies(tester), isNot(contains(renote.body)));
      await tester.tap(find.byKey(const ValueKey('user.tabView.renotes')));
      await tester.pumpAndSettle();
      expect(await saved(), isA<UserTabView>().having((v) => v.renotes, 'renotes', isTrue).having((v) => v.relatedRenotes, 'related', isTrue));

      // メディア: まだ選んでいなければチップで FOW。横に並んだ種類を 2 つ選ぶ。
      await tester.tap(find.byKey(const ValueKey('user.tabView.media')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('user.tabView.media.list')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('user.tabView.media.image')));
      await tester.pumpAndSettle();
      expect(shownBodies(tester), [img.body]);
      await tester.tap(find.byKey(const ValueKey('user.tabView.media.video')));
      await tester.pumpAndSettle();
      expect(shownBodies(tester), [img.body, vid.body]);
      await tester.tap(find.byKey(const ValueKey('$userTabMediaFowId.confirm')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('user.tabView.media.list')), findsNothing);
      expect(find.text('メディア 2'), findsOneWidget);
      // チップで絞り込まない ↔ 前の選び方。
      await tester.tap(find.byKey(const ValueKey('user.tabView.media')));
      await tester.pumpAndSettle();
      expect(shownBodies(tester), [img.body, vid.body, curry.body], reason: 'リノートは関連だけ(前後に関連が無い)');
      await tester.tap(find.byKey(const ValueKey('user.tabView.media')));
      await tester.pumpAndSettle();
      expect(shownBodies(tester), [img.body, vid.body]);
      // FOW のキャンセルは開いたときへ巻き戻す。
      await tester.tap(chevron('media'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('user.tabView.media.off')));
      await tester.pumpAndSettle();
      expect(shownBodies(tester), [img.body, vid.body, curry.body], reason: 'リノートは関連だけ(前後に関連が無い)');
      await tester.tap(find.byKey(const ValueKey('$userTabMediaFowId.cancel')));
      await tester.pumpAndSettle();
      expect(shownBodies(tester), [img.body, vid.body]);
    });
  });
}
