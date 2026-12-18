import 'known_followers.dart';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';
import 'package:rasq_store/rasq_store.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:go_router/go_router.dart';

import '../web/content_menu.dart' show ContentMenuArea;
import '../web/tile_link.dart' show TileLink;
import '../../app/navigation.dart';
import '../../app/router.dart';
import '../../app/providers.dart';
import '../../shell/header_account_button.dart' show HeaderAccountButton;
import '../dm/dm_providers.dart' show dmRoomsProvider;
import '../post/rasq_selection_area.dart';
import '../../l10n/l10n.dart';
import '../theme/icon_theme/icon_hint_defaults.dart' show readAvatarRounded, watchAvatarRounded;
import '../post/open_link.dart' show externalUrlLauncherProvider, openLinkFromPost;
import '../post/share_out.dart' show showExternalProfileShare;
import '../settings/settings_dsl.dart' show settingsAreaProvider;
import '../../shell/headers.dart';
import '../../shell/third_column.dart' show fowColumnOf;
import '../../text/inline_spans.dart';
import '../child_safe/child_safe_providers.dart' show childGateProvider;
import '../clips/clip_providers.dart';
import '../collections/rasq_collections.dart';
import '../profile/rasq_links_on_sns_profile.dart';
import '../home/post_row.dart';
import '../home/timeline_providers.dart';
import '../trend/tendency_profile.dart';
import 'hidden_follow_fow.dart';
import 'user_list.dart';
import 'user_menu_actions.dart';
import 'user_providers.dart';
import '../nodeprog/tl_components.dart' show TlDisplayMode;
import '../nodeprog/tl_sections_view.dart' show TlPostsDisplay;
import 'user_tab_view.dart';
import '../ads/timeline_ads.dart';
import '../theme/icon_theme/icon_theme_reader.dart' show iconThemeProvider;
import '../theme/icon_theme/rasq_theme_spec.dart' show RasqThemeSpec;
import '../theme/theme_display.dart';
import 'open_mention.dart';

/// ユーザーページ(通常 / 自分 / 制限 / ノーヒット). タブ: ノート / 返信 / 引用 / メディア / クリップ.
/// 選んでいるタブをもう一度押すと、いちばん上へ / 並べ替え・絞り込みのパネル (D-514、[showUserTabViewPanel])。
class UserPageScreen extends ConsumerStatefulWidget {
  const UserPageScreen({super.key, required this.userId, this.initial, this.account});
  final String userId;
  final UserSummary? initial;

  /// この人を引いたアカウント(`AccountId.key`、D-469)。ページはこのアカウントのセッションで引く。
  /// null = [initial] の人自身のアカウント(D-155。自分のページならそのアカウント、ほかの人なら現在のアカウントへ縮退)。
  final String? account;

  /// ページを引くアカウント (D-469)。投稿の作者(`initial`)の `AccountId` は**その人の**サーバーとハンドルで、
  /// ログイン中のアカウントではない(自分のときだけ一致する)ので、それで選ぶと、総合表示で現在のアカウントが別のサーバー /
  /// 別の SNS のとき、ほかの人の id を別のサーバーで引いて「このユーザーは存在しないようです」になっていた。
  String? get accountKey => account ?? initial?.account.key;
  @override
  ConsumerState<UserPageScreen> createState() => _UserPageScreenState();
}

class _UserPageScreenState extends ConsumerState<UserPageScreen> {
  /// ヘッダーのアカウントのボタン / 「元のサーバーで表示」で切り替えたアカウント (D-724)。画面の外に置く
  /// (カラムを移って作り直されても切り替えたまま、投稿の詳細の D-723 と同じ)。
  String get _switchKey => '${widget.userId}@${widget.accountKey}';
  ({String userId, String account})? get _switched => ref.read(userAccountSwitchProvider)[_switchKey];
  String get _userId => _switched?.userId ?? widget.userId;
  String? get _acct => _switched?.account ?? widget.accountKey;
  bool _resolving = false;

  /// [u] を [target] のアカウントのサーバーで引き直して切り替える。見つからなければ知らせて、そのまま。
  Future<void> _switchTo(UserSummary u, AccountId target) async {
    final opened = widget.accountKey;
    if (target.key == opened) {
      ref.read(userAccountSwitchProvider.notifier).set(_switchKey, null);
      return;
    }
    final s = ref.read(usableSessionsProvider).where((x) => x.account == target).firstOrNull;
    if (s == null) return;
    setState(() => _resolving = true);
    UserProfile? found;
    try {
      final session = ref.read(pluginRegistryProvider).session(s);
      final host = u.account.instance.toLowerCase() == target.instance.toLowerCase() ? null : u.account.instance;
      found = await session.userByHandle(u.handle, host: host);
    } catch (e) {
      debugPrint('user switch ${u.key} → $target: $e');
    }
    if (!mounted) return;
    setState(() => _resolving = false);
    if (found == null) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(context.l10n.usersNotFoundOnAccount('$target'))));
      return;
    }
    ref.read(userAccountSwitchProvider.notifier).set(_switchKey, (userId: found.summary.id, account: target.key));
  }

  /// 元のサーバーで表示 (D-724): その人のサーバーのアカウントがあればそれに切り替え、無ければ外のブラウザでプロフィール。
  Future<void> _showOnOrigin(UserSummary u) async {
    final there = ref.read(usableSessionsProvider).where((s) => s.account.instance.toLowerCase() == u.account.instance.toLowerCase()).firstOrNull;
    if (there != null) return _switchTo(u, there.account);
    await ref.read(externalUrlLauncherProvider)(Uri.https(u.account.instance, '/@${u.handle}'));
  }

  /// アカウントの key(`kind:instance:handle`)→ AccountId。ログイン中のものはそのまま、ほかは key を読む。
  AccountId? _accountOf(String k) {
    final known = ref.read(usableSessionsProvider).where((s) => s.account.key == k).firstOrNull?.account;
    if (known != null) return known;
    final parts = k.split(':');
    if (parts.length < 3) return null;
    final kind = SnsKind.values.asNameMap()[parts.first];
    return kind == null ? null : AccountId(kind: kind, instance: parts.sublist(1, parts.length - 1).join(':'), handle: parts.last);
  }

  /// その人のサーバーが、いま見ているアカウントのサーバーと違うか。
  bool _isRemote(UserSummary? u) {
    if (u == null) return false;
    final viewing = _acct == null ? null : _accountOf(_acct!);
    return viewing != null && u.account.instance.isNotEmpty && u.account.instance.toLowerCase() != viewing.instance.toLowerCase();
  }

  /// 自己紹介と項目の絵文字 (D-703): 閲覧中のサーバーの絵文字に、その人が持ってきた絵文字(リモートの人の分)を重ねる。
  Map<String, Uri?> _emojisOf(UserSummary u) {
    final server = ref.watch(emojiCacheProvider);
    return u.emojis.isEmpty ? server : withEmojiOwner({...server, ...u.emojis}, server);
  }

  bool _showRestricted = false;

  /// 投稿のタブ(並び = タブの順。クリップ/Play はこの後ろ)。
  static const _postTabs = [UserPostsFilter.posts, UserPostsFilter.replies, UserPostsFilter.quotes, UserPostsFilter.media];

  /// タブの名前(最初に開くタブの設定に持つ、D-902)。
  static final _tabIds = [for (final f in _postTabs) f.name, 'clips'];

  /// タブの一覧の位置(選んでいるタブをもう一度押したとき、いちばん上か、D-514)。
  final _nested = GlobalKey<NestedScrollViewState>();

  /// 並べ替え・絞り込みのパネルの指向性 / 刺激性の欄に指が触れている (D-514)。その間はタブの横のスワイプと戻るジェスチャーを止める。
  final _chartHeld = ValueNotifier(false);

  /// タブごとの検索の語 (D-514)。保存しない(このページを開いている間だけ)。
  final _queries = {for (final f in _postTabs) f: ValueNotifier('')};

  /// 開いている並べ替え・絞り込みの FOW (D-521)。ページが閉じたら閉じて、閉じ終わってから下の値を捨てる
  /// (ふつうの FOW は後ろを触れるので、開いたままページを離れられる)。
  Future<void>? _panel;
  late final OverlayManager _manager;

  @override
  void initState() {
    super.initState();
    // dispose で ref を使わないよう、先に掴む。
    _manager = ref.read(overlayManagerProvider);
  }

  @override
  void dispose() {
    void release() {
      _chartHeld.dispose();
      for (final q in _queries.values) {
        q.dispose();
      }
    }

    final panel = _panel;
    if (panel == null) {
      release();
    } else {
      _manager.close(userTabViewPanelId);
      panel.whenComplete(release);
    }
    super.dispose();
  }

  /// 選んでいるタブをもう一度押した (D-514)。一覧が下へ進んでいれば、まずいちばん上へ(下のナビの D-505 と同じ「押し直すと上へ」)。
  /// いちばん上なら、並べ替え・絞り込みの FOW を開く(開いていれば閉じる)。D-521: ふつうのフッター付きの FOW(カラムの下に
  /// ドック)なので、タブにつながった形のときのようにヘッダーを畳んでタブを上に留めることはしない。
  Future<void> _onSelectedTabTap(int i, UserProfile p, String label) async {
    if (i >= _postTabs.length) return;
    final inner = _nested.currentState?.innerController;
    if (inner != null && inner.hasClients && inner.positions.any((x) => x.pixels > 0.5)) {
      await inner.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);
      return;
    }
    await _openTabView(i, p, label);
  }

  Future<void> _openTabView(int i, UserProfile p, String label) async {
    if (i >= _postTabs.length) return;
    if (_panel != null) {
      _manager.close(userTabViewPanelId);
      return;
    }
    final f = _postTabs[i];
    if (!mounted) return;
    final panel = showUserTabViewPanel(
      context,
      ref,
      tab: f,
      tabLabel: label,
      query: _queries[f]!,
      chartHeld: _chartHeld,
      postsKey: (id: p.summary.id, filter: f, account: _acct),
      column: fowColumnOf(context),
      hasPinned: f == UserPostsFilter.posts && p.pinnedPosts.isNotEmpty,
      usesRenoteLabel: p.summary.account.kind == SnsKind.misskey,
    );
    _panel = panel;
    await panel;
    _panel = null;
  }

  /// 再読み込み (D-899 → D-902: ヘッダーのボタンから、引っ張る / タブの上のタイルへ): プロフィールと投稿・クリップを取り直す。
  /// 取り直しているあいだも今の中身は出したまま(取り直しが返るまで待つ)。
  Future<void> _reload() async {
    final acct = _acct;
    final id = ref.read(userProfileProvider((id: _userId, account: acct))).value?.summary.id ?? _userId;
    for (final f in UserPostsFilter.values) {
      ref.invalidate(userPostsProvider((id: id, filter: f, account: acct)));
      ref.invalidate(userPostsMoreProvider((id: id, filter: f, account: acct)));
    }
    ref.invalidate(userClipsProvider(id));
    try {
      await Future.wait([
        ref.refresh(userProfileProvider((id: _userId, account: acct)).future),
        ref.read(userPostsProvider((id: id, filter: UserPostsFilter.posts, account: acct)).future),
      ]);
    } catch (e) {
      debugPrint('user page reload: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    // 切り替えたアカウント (D-724): ほかのカラムの同じ画面と同じものを見る。
    ref.watch(userAccountSwitchProvider.select((m) => m[_switchKey]));
    final acct = _acct; // 引いたアカウントで展開 (D-155 / D-469)
    final profile = ref.watch(userProfileProvider((id: _userId, account: acct)));
    final me = ref.watch(currentUserProvider);
    // 見ているアカウント = このページを引いたセッションのアカウント (D-421。総合表示でも、そのアカウントの自分のページは「自分」)。
    final viewer = ref.watch(viewerForAccountProvider(acct));
    final manager = ref.watch(overlayManagerProvider);
    final title = profile.value?.summary.displayName ?? widget.initial?.displayName ?? (profile.hasError ? '@${widget.initial?.handle ?? ''}' : '');

    final pageTheme = _pageTheme(profile.value?.summary ?? widget.initial, viewer);
    return ThemedSurface(
      spec: pageTheme,
      followBrightness: ref.watch(themeFollowBrightnessProvider),
      child: Scaffold(
      appBar: RasqPageHeader(
        title: title,
        onMore: () => _userMenu(context, manager, profile.value?.summary ?? widget.initial, profile.value, theme: pageTheme),
        // どのアカウントで見ているか / 切り替え (D-724、投稿の詳細と同じ)。
        leading: (profile.value?.summary ?? widget.initial) == null
            ? null
            : HeaderAccountButton(
                key: const ValueKey('user.accountButton'),
                id: 'user.account',
                account: acct == null ? null : _accountOf(acct),
                size: RasqSizes.avatarSm,
                busy: _resolving,
                marked: [if (widget.accountKey case final k?) ?_accountOf(k)],
                markLabel: context.l10n.postDetailOpenedAccount,
                onPick: (a) => _switchTo(profile.value?.summary ?? widget.initial!, a),
              ),
        // ヘッダーには「元のサーバーで表示」と「…」だけ (D-902)。再読み込みはヘッダーより上まで引っ張る / タブの上のタイル、
        // DM はフォローの横の丸いボタンへ移した。
        actions: [
          // 元のサーバーで表示 (D-724): ほかのサーバーの人のときだけ。
          if (_isRemote(profile.value?.summary ?? widget.initial))
            RasqIconButton(
              key: const ValueKey('user.showOnOrigin'),
              icon: Icons.travel_explore,
              tooltip: context.l10n.usersShowOnOrigin((profile.value?.summary ?? widget.initial)!.account.instance),
              onPressed: () => _showOnOrigin(profile.value?.summary ?? widget.initial!),
            ),
        ],
      ),
      body: profile.when(
        loading: () => const RasqLoading(),
        error: (e, _) {
          final code = e is SnsApiException ? e.code : ErrorCode.internalServerError.copyWith(message: '$e');
          if (code.code == '404' || code.code == '400') return const _NoHit();
          return RasqErrorView(code: code, onRetry: () => ref.invalidate(userProfileProvider((id: _userId, account: acct))), retryLabel: context.l10n.usersReload);
        },
        data: (p) {
          final isSelf = isViewerSelf(p.summary, viewer, me: me, viewerId: ref.watch(viewerUserIdProvider(acct)));
          final keyUser = viewer == null ? p.summary.key : followUserKey(viewer, p.summary.id);
          final st = viewer == null ? const FollowState() : ref.watch(followStateOfProvider((viewer: viewer.key, user: keyUser)));
          final restricted = (p.isSuspended || st.blocked || st.blockedBy) && !_showRestricted;
          // 返信TL / 引用TL (D-069): 返信と引用はそれぞれのタブに振り分ける
          // (ノートには両方とも流さない。純リノートはノートに残る)。
          final labels = [context.l10n.usersPageTabNotes, context.l10n.usersPageTabReplies, context.l10n.usersPageTabQuotes, context.l10n.usersPageTabMedia, context.l10n.usersPageTabClips];
          final views = ref.watch(settingsAreaProvider(userPageTabsKvArea)).value ?? const <String, Object?>{};
          // 選んでいるタブの ∨ = 並べ替え・絞り込み (D-514)。クリップ/Play には無い。変えているタブは名前の右肩に点。
          return ListenableBuilder(
            listenable: Listenable.merge([_chartHeld, ..._queries.values]),
            builder: (context, _) {
              final tabs = [
                for (final (i, f) in _postTabs.indexed) RasqTabItem(labels[i], dot: !restricted && (!UserTabView.fromJson(views[f.name]).isDefault || _queries[f]!.value.trim().isNotEmpty)),
                RasqTabItem(labels[4], chevron: false),
              ];
              final held = _chartHeld.value;
              return PopScope(
                // 指をチャートに置いている間は、端からの戻るジェスチャーで閉じない (D-514)。
                canPop: !held,
                child: RasqCollapsibleTabScaffold(
            nestedScrollKey: _nested,
            // 最初に開くタブ (D-902) と、ヘッダーより上まで引っ張ったときの再読み込み。
            initialIndex: watchUserPageDefaultTab(ref, 'sns', _tabIds),
            onRefresh: _reload,
            tabViewPhysics: held ? const NeverScrollableScrollPhysics() : null,
            header: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              RasqUserTileLarge(
                profile: p,
                isSelf: isSelf,
                following: isSelf ? null : st.following,
                followedBy: st.followedBy,
                requested: st.requested,
                restricted: restricted,
                onShowRestricted: () => setState(() => _showRestricted = true),
                // アイコン / バナーのタップで全画面表示 (D-177)。
                // アイコンの角丸 (テーマの予約ビット。TL の PostRow と同じく、出す範囲の設定に関わらず枠の形だけは従う)。
                avatarRounded: watchAvatarRounded(ref, p.summary.avatarUrl),
                onAvatarTap: p.summary.avatarUrl == null ? null : () => context.openImage(p.summary.avatarUrl!, title: p.summary.displayName),
                onBannerTap: p.bannerUrl == null ? null : () => context.openImage(p.bannerUrl!, title: p.summary.displayName),
                // 自己紹介は直接選べる (D-599)。
                bio: p.description == null ? null : RasqSelectionArea(key: const ValueKey('user.bio.selectable'), child: ContentMenuArea(child: RasqRichText(InlineSpans.parse(p.description!, emojis: _emojisOf(p.summary), onLink: (u) => openLinkFromPost(context, u), onMention: (handle, host) => openMention(context, ref, handle: handle, host: host ?? p.summary.account.instance, account: acct), onHashtag: (t) => context.pushTrend(t)), style: RasqTypography.body))),
                onFollowTap: () => ref.read(userListHelperProvider).toggleFollow(p.summary, account: acct),
                onEditTap: () => context.push(Routes.profileEdit),
                onNotifyTap: () {},
                // DM (D-902): ヘッダーから、フォローの横の丸いボタンへ。
                onDmTap: _canDm(p.summary) ? () => _openDm(p.summary) : null,
                onFollowingTap: () => context.pushFollows(p.summary, followers: false, account: acct),
                onFollowersTap: () => context.pushFollows(p.summary, followers: true, account: acct),
                // 🔒 の説明 (D-791): 非公開にしていること + Misskey でできること + 設定へ。
                onHiddenCountLongPress: (anchor, key, visibility, label, _) => showHiddenFollowExplain(ref, anchor, key: key, visibility: visibility, label: label),
                onLinkTap: (u) => openLinkFromPost(context, u),
                // 項目のリンクの長押し (D-928): 本文のリンクと同じ FOW(アカウントを選んで / アプリ内ブラウザ / Web ブラウザ / コピー / 共有)。
                onLinkLongPress: (u, anchor) => TileLink.preview(u).choose(context, anchorRect: anchor),
                // 名前の絵文字 (D-560): 閲覧中のサーバーの絵文字 + その人が持ってきた絵文字(認証マークなど)。
                nameSpans: InlineSpans.name(p.summary, emojis: ref.watch(emojiCacheProvider)),
                // 項目の名前と値の絵文字 (D-703): 名前と同じ表(サーバーの絵文字 + その人が持ってきた絵文字)。
                textSpans: (t) => InlineSpans.parseSimple(t, emojis: _emojisOf(p.summary)),
                // 項目の @ハンドル (D-560): その人のページへ。ホストが無ければ、このプロフィールの人のサーバーの人。
                onMentionTap: (handle, host) => openMention(context, ref, handle: handle, host: host ?? p.summary.account.instance, account: acct),
                // 「〇〇さんと〇〇さん、他 N 人以上にフォローされています」(D-950)。自分と制限中は出さない。
                belowCounts: isSelf || restricted || viewer == null ? null : KnownFollowersLine(userId: p.summary.id, account: acct, onTap: () => context.pushFollows(p.summary, followers: true, account: acct)),
              ),
              // この人の RASQ アカウントと、ほかにつないでいるアカウント (D-312)。制限中 / 凍結中は出さない。
              if (!restricted && !p.isSuspended) RasqLinksOnSnsProfile(profile: p),
            ]),
            tabs: RasqTabs(
              items: tabs,
              onSelectedTabTap: restricted ? null : (i, _) => _onSelectedTabTap(i, p, labels[i]),
              onTabLongPress: restricted ? null : (i) => _openTabView(i, p, labels[i]),
              trailing: UserPageDefaultTabButton(page: 'sns', ids: _tabIds, labels: labels),
            ),
            tabViews: restricted
                ? [for (final _ in tabs) RasqEmptyView(title: context.l10n.usersRestrictedTitle, hint: context.l10n.usersRestrictedHint)]
                : [
                    _UserPosts(onReload: _reload, userId: p.summary.id, account: acct, filter: UserPostsFilter.posts, pinned: p.pinnedPosts, query: _queries[UserPostsFilter.posts]!),
                    _UserPosts(onReload: _reload, userId: p.summary.id, account: acct, filter: UserPostsFilter.replies, query: _queries[UserPostsFilter.replies]!),
                    _UserPosts(onReload: _reload, userId: p.summary.id, account: acct, filter: UserPostsFilter.quotes, query: _queries[UserPostsFilter.quotes]!),
                    _UserPosts(onReload: _reload, userId: p.summary.id, account: acct, filter: UserPostsFilter.media, query: _queries[UserPostsFilter.media]!),
                    _UserClips(userId: p.summary.id),
                  ],
                ),
              );
            },
          );
        },
      ),
    ),
    );
  }

  /// このページのテーマ (D-587): この人のアイコンに埋め込まれたテーマ(設定の出す範囲・着せ替えとの優先・ミュートを見る)。
  RasqThemeSpec? _pageTheme(UserSummary? u, AccountId? viewer) {
    final avatar = u?.avatarUrl;
    if (u == null || avatar == null) return null;
    final spec = ref.watch(iconThemeProvider(avatar.toString())).value;
    if (spec == null) return null;
    final author = viewer == null ? null : (viewer: viewer, userId: u.id);
    return watchThemeVisible(ref, origin: ThemeOrigin.icon, spec: spec, author: author) ? spec : null;
  }

  Future<void> _userMenu(BuildContext context, OverlayManager manager, UserSummary? u, UserProfile? p, {RasqThemeSpec? theme}) async {
    if (u == null) return;
    final l10n = context.l10n;
    final box = context.findRenderObject() as RenderBox?;
    final anchor = box == null ? const Rect.fromLTWH(0, 80, 1, 1) : Rect.fromLTWH(box.size.width - 48, 56, 40, 40);
    final acct = _acct;
    // このページを開いているアカウント (D-155 / D-421)。RASQ リストの項目の id も、ミュート / ブロック / 報告も、このサーバーのもの。
    final viewer = ref.read(viewerForAccountProvider(acct));
    final st = viewer == null ? const FollowState() : ref.read(followStateProvider.notifier).of(viewer.key, followUserKey(viewer, u.id));
    final via = viewer;
    final snsSession = ref.read(sessionForAccountProvider(acct));
    final pick = await manager.showDropdown<String>(id: 'user.menu', anchor: anchor, items: [
      RasqDropdownItem(l10n.usersMenuCopyLink, 'copy'),
      // DM・リスト・アンテナ・リノートのミュート (2026-11-26)。SNS ができるものだけ。
      if (_canDm(u)) RasqDropdownItem(l10n.usersMenuDm, 'dm'),
      if (snsSession != null && snsSupportsLists(snsSession)) RasqDropdownItem(l10n.usersMenuAddToList, 'list'),
      if (snsSession?.supportsAntennas ?? false) RasqDropdownItem(l10n.usersMenuAddToAntenna, 'antenna'),
      if (snsSession?.supportsRenoteMute ?? false) RasqDropdownItem(l10n.usersMenuRenoteMute, 'renoteMute'),
      if (p != null) RasqDropdownItem(l10n.usersMenuShareExternal, 'shareExternal'),
      if (via != null && ref.read(hasRasqAccountProvider)) RasqDropdownItem(l10n.usersMenuAddToRasqList, 'rasqList'),
      if (u.account.kind != SnsKind.bluesky) RasqDropdownItem(l10n.usersMenuServerInfo, 'server'),
      RasqDropdownItem(st.muted ? l10n.usersMenuUnmute : l10n.usersMenuMute, 'mute', accent: true),
      RasqDropdownItem(st.blocked ? l10n.usersMenuUnblock : l10n.usersMenuBlock, 'block', destructive: true),
      RasqDropdownItem(l10n.usersMenuReport, 'report', destructive: true),
      // テーマを出しているときだけ (D-587): 値でミュート(解除は設定のミュートしたテーマ)。
      if (theme != null) RasqDropdownItem(l10n.themeMuteThis, 'muteTheme', destructive: true),
    ]);
    if (pick == 'muteTheme' && theme != null) return muteTheme(ref, theme, ThemeOrigin.icon);
    if (pick == 'dm') return _openDm(u);
    // 他のアプリで共有 (D-603 / D-604): プロフィールのタイル + 帯。文面の 3 行目なし。
    if (pick == 'shareExternal' && p != null) {
      final rounded = readAvatarRounded(ref, p.summary.avatarUrl);
      return showExternalProfileShare(ref, p, viewer: viewer, avatarRounded: rounded);
    }
    if (pick == 'copy') {
      await Clipboard.setData(ClipboardData(text: (p?.profileUrl ?? Uri.https(u.account.instance, '/@${u.handle}')).toString()));
      return;
    }
    // SNS の操作と、RASQ リスト / サーバー情報 (D-343 / D-345)。RASQ アカウントページの「…」と同じ処理 (D-878)。
    if (pick != null && snsUserMenuActions.contains(pick)) await runSnsUserAction(ref, action: pick, u: u, acct: acct, anchor: anchor, toast: _toast);
  }

  void _toast(String m) {
    if (mounted) ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(m)));
  }

  /// DM を送れるか: 自分ではなく、DM のある SNS(Bluesky 以外)。
  bool _canDm(UserSummary? u) {
    if (u == null || u.account.kind == SnsKind.bluesky) return false;
    final viewer = ref.read(viewerForAccountProvider(_acct));
    return viewer == null || isViewerSelf(u, viewer, me: ref.read(currentUserProvider), viewerId: ref.read(viewerUserIdProvider(_acct))) == false;
  }

  /// この人との DM のルームへ(あれば今のルーム)。
  void _openDm(UserSummary u) {
    final rooms = ref.read(dmRoomsProvider).value ?? const <DmRoom>[];
    final room = rooms.where((r) => r.peer.id == u.id).firstOrNull ?? DmRoom(id: 'dm:${u.id}', peer: u);
    // DM のタブへ移ってから、そのタブの中でルームを開く(ほかのタブからルームの道を直接積むと、ナビゲーターがぶつかる)。
    final router = ref.read(routerProvider);
    router.go(Routes.dm);
    WidgetsBinding.instance.addPostFrameCallback((_) => router.push(Routes.dmRoom(room.peer.id), extra: room));
  }
}

class _UserPosts extends ConsumerWidget {
  const _UserPosts({required this.userId, required this.filter, required this.query, required this.onReload, this.pinned = const [], this.account});
  final String userId;

  /// いちばん上の「新しい投稿を読み込む」(D-902)。
  final Future<void> Function() onReload;
  final UserPostsFilter filter;
  final List<Post> pinned;
  final String? account;

  /// このタブの検索の語 (D-514)。
  final ValueListenable<String> query;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (id: userId, filter: filter, account: account);
    final page = ref.watch(userPostsProvider(key));
    // 下まで来たら続きを読む (ユーザー指定 2026-11-23)。
    final more = ref.watch(userPostsMoreProvider(key));
    // チャイルドセーフ (D-454、セキュリティ確認 2026-10-09 の [9]): ピン留め(プロフィールに付いてくる投稿)にも、投稿一覧
    // (userPostsProvider)と同じ保護者の表示制限を掛けてから混ぜる。
    final pinned = ref.watch(childGateProvider).filterPosts(this.pinned);
    final actions = ref.watch(sessionForAccountProvider(account))?.actions ?? const <ActionDescriptor>[];
    final notifier = ref.read(timelineProvider(TimelineKind.home).notifier);
    final scheme = Theme.of(context).colorScheme;
    final view = watchUserTabView(ref, filter);
    // 指向性 / 傾向に合う順は、トレンドの設定の好きなジャンル / 例を使う(使うときだけ読む)。
    final base = view.limitsDirection || view.limitsStimulus || view.sort == UserTabSort.tendency ? ref.watch(tendencyProfileProvider).value : null;
    return page.when(
      loading: () => const RasqLoading(),
      error: (e, _) => RasqErrorView(code: e is SnsApiException ? e.code : ErrorCode.internalServerError.copyWith(message: '$e'), onRetry: () => ref.invalidate(userPostsProvider((id: userId, filter: filter, account: account))), retryLabel: context.l10n.usersReload),
      data: (p) => ValueListenableBuilder<String>(valueListenable: query, builder: (context, q, _) {
        // 並べ替え・絞り込み (D-514): ピン留めは絞るだけで上に(並べ替えない)、残りに並べ替えも掛ける。
        final rest = [...p.items, ...more.items].where((x) => !pinned.any((pin) => pin.id == x.id)).toList();
        final top = UserPageReloadTile(key: ValueKey('user.reloadTile.${filter.name}'), onLoad: onReload);
        // 空でも、いちばん上のタイルと引っ張る再読み込みは使える (D-902)。
        Widget emptyWith(Widget empty) => ListView(key: ValueKey('user.posts.${filter.name}'), children: [top, SizedBox(height: 320, child: empty)]);
        if (pinned.isEmpty && rest.isEmpty) return emptyWith(RasqEmptyView(title: context.l10n.usersPostsEmpty));
        final shownPinned = view.visiblePins(applyUserTabView(pinned, view, query: q, base: base, sorted: false));
        final items = [...shownPinned, ...applyUserTabView(rest, view, query: q, base: base)];
        if (items.isEmpty) return emptyWith(RasqEmptyView(key: const ValueKey('user.tabView.empty'), title: context.l10n.userPageViewEmptyTitle, hint: context.l10n.userPageViewEmptyHint));
        // 表示モード (D-983): 会話のまとまり / 投稿した人。ホームの TL のタブと同じ部品で、読み込んだ分を並べ直す。
        if (view.display != TlDisplayMode.timeline) {
          return ListView(key: ValueKey('user.posts.${filter.name}.${view.display.name}'), padding: const EdgeInsets.only(bottom: 80), children: [
            top,
            TlPostsDisplay(key: ValueKey('user.display.${view.display.name}'), posts: items, mode: view.display, scrollable: false, kind: TimelineKind.home),
          ]);
        }
        final pinnedCount = shownPinned.length;
        // 投稿の間の広告 (D-438)。ピン留めの間には置かない。
        final ads = {for (final g in timelineAdGaps(ref, items)) if (g > pinnedCount) g};
        final adOrdinal = {for (final (n, g) in (ads.toList()..sort()).indexed) g: n};
        final list = ListView.separated(
          key: ValueKey('user.posts.${filter.name}'),
          padding: const EdgeInsets.only(bottom: 80),
          itemCount: 1 + items.length + (more.loading ? 1 : 0),
          // タイルは下に線を持つので、その下には区切りを入れない。
          separatorBuilder: (_, i) => i == 0 ? const SizedBox.shrink() : const Divider(),
          itemBuilder: (_, row) {
            if (row == 0) return top;
            final i = row - 1;
            if (i >= items.length) return const Padding(key: ValueKey('user.posts.more'), padding: EdgeInsets.all(RasqSpacing.md), child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))));
            final post = items[i];
            final isPinned = i < pinnedCount;
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (ads.contains(i)) ...[TimelineAdSlot(key: ValueKey('user.ad.$i'), ordinal: adOrdinal[i]!), const Divider()],
              if (isPinned) Padding(padding: const EdgeInsets.fromLTRB(RasqSpacing.page + RasqSizes.avatarLg + RasqSpacing.md, 6, 0, 0), child: Row(children: [Icon(Icons.push_pin, size: 14, color: scheme.onSurfaceVariant), const SizedBox(width: 4), Text(context.l10n.usersPinnedBadge, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant))])),
              // ダイジェスト (D-514) = 小表示(D-156 のインラインフレーム)。
              if (view.digest)
                Padding(padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page, vertical: RasqSpacing.xs), child: InlinePostFrame(key: ValueKey('user.digest.${post.id}'), post: post, onTap: () => context.pushPost(post)))
              else
                PostRow(post: post, actions: actions, onAction: (a, {args = const {}}) => notifier.perform(post, a, args: args), onTap: () => context.pushPost(post)),
            ]);
          },
        );
        // 右端のつまめるバー (D-651、ユーザー指定 2026-11-23「スライダーを右カラムにも」)と、下まで来たら続き。
        return NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.depth == 0 && n.metrics.axis == Axis.vertical && n.metrics.extentAfter < 600 && !more.done && !more.loading) {
              unawaited(ref.read(userPostsMoreProvider(key).notifier).load());
            }
            return false;
          },
          child: RasqSlideBar(child: list),
        );
      }),
    );
  }
}

/// クリップ/Play タブ (D-032/D-039): 対象ユーザーの公開クリップ一覧
/// (タップでクリップTL)+ **Play の外部リンク**(RASQ 内では実行しない)。
/// SNS がどちらも非対応なら従来どおりのプレースホルダー。
class _UserClips extends ConsumerWidget {
  const _UserClips({required this.userId});
  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clips = ref.watch(userClipsProvider(userId));
    final plays = ref.watch(userPlaysProvider(userId)).value;
    final scheme = Theme.of(context).colorScheme;
    return clips.when(
      loading: () => const RasqLoading(),
      error: (e, _) => RasqErrorView(code: e is SnsApiException ? e.code : ErrorCode.internalServerError.copyWith(message: '$e'), onRetry: () => ref.invalidate(userClipsProvider(userId)), retryLabel: context.l10n.usersReload),
      data: (list) {
        if (list == null && plays == null) return RasqEmptyView(title: context.l10n.usersClipsUnsupportedTitle, hint: context.l10n.usersClipsUnsupportedHint);
        if ((list ?? const []).isEmpty && (plays ?? const []).isEmpty) return RasqEmptyView(title: context.l10n.usersClipsEmpty);
        return ListView(children: [
          if ((list ?? const []).isNotEmpty) ...[
            RasqSectionHeader(title: context.l10n.usersClipsHeader, topMargin: 0),
            for (final c in list!) ...[
              RasqListTile(
                title: c.name,
                subtitle: [if (c.notesCount != null) context.l10n.usersClipNoteCount(c.notesCount!), if (c.description?.isNotEmpty == true) c.description!].join(context.l10n.usersClipSubtitleSeparator),
                leading: Icon(Icons.collections_bookmark_outlined, color: scheme.onSurfaceVariant),
                onTap: () => context.pushClip(c),
              ),
              const Divider(height: 1),
            ],
          ],
          if ((plays ?? const []).isNotEmpty) ...[
            const RasqSectionHeader(title: 'Play'),
            for (final p in plays!) ...[
              RasqListTile(
                title: p.title,
                subtitle: p.summary,
                leading: Icon(Icons.play_circle_outline, color: scheme.onSurfaceVariant),
                trailing: const Icon(Icons.north_east, size: 18),
                onTap: () => launchUrl(p.url, mode: LaunchMode.externalApplication),
              ),
              const Divider(height: 1),
            ],
          ],
        ]);
      },
    );
  }
}

/// ユーザーページ(ノーヒット): グレーの空タイル + 「このユーザーは存在しないようです。」
class _NoHit extends StatelessWidget {
  const _NoHit();
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(children: [
      Container(height: 120, color: scheme.surfaceContainerLow),
      Padding(
        padding: const EdgeInsets.all(RasqSpacing.page),
        child: Row(children: [
          Container(width: 56, height: 56, decoration: BoxDecoration(color: scheme.surfaceContainerHighest, shape: BoxShape.circle)),
          const Spacer(),
          Container(width: 96, height: 32, decoration: BoxDecoration(color: scheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(16))),
        ]),
      ),
      const SizedBox(height: 24),
      Text(context.l10n.usersNotFound, style: RasqTypography.bodySmall),
    ]);
  }
}

/// ユーザーのページで切り替えたアカウント (D-724): 開いたときの `userId@account` → そのアカウントでの (userId, account)。
class UserAccountSwitch extends Notifier<Map<String, ({String userId, String account})>> {
  @override
  Map<String, ({String userId, String account})> build() => const {};

  void set(String key, ({String userId, String account})? v) {
    final next = {...state}..remove(key);
    if (v != null) next[key] = v;
    while (next.length > 100) {
      next.remove(next.keys.first);
    }
    state = next;
  }
}

final userAccountSwitchProvider = NotifierProvider<UserAccountSwitch, Map<String, ({String userId, String account})>>(UserAccountSwitch.new);
