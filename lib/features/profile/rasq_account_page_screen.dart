import '../nodeprog/tl_components.dart' show TlDisplayMode;
import '../nodeprog/tl_sections_view.dart' show TlPostsDisplay;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_design/rasq_design.dart' as design show RasqNotice;
import 'package:rasq_plugin_api/rasq_plugin_api.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart' show OverlayManager, OverlayPresets, RasqDropdownItem;
import 'package:url_launcher/url_launcher.dart';

import '../web/content_menu.dart' show ContentMenuArea;
import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../backend/orgate_client.dart';
import '../../backend/rasq_account.dart';
import '../../backend/rasq_account_page_api.dart';
import '../../backend/rasq_collections_api.dart';
import '../../l10n/l10n.dart';
import '../theme/icon_theme/icon_hint_defaults.dart' show readAvatarRounded, watchAvatarRounded;
import '../dm/dm_providers.dart' show dmRoomsProvider;
import '../vc/astell_providers.dart' show astellFollowingProvider;
import '../post/repost_policy.dart' show RepostVerdict, prohibitsReposting;
import '../post/share_out.dart' show showExternalProfileShare;
import '../servers/server_info_tile.dart' show showServerInfoFow;
import '../settings/settings_dsl.dart' show settingsAreaProvider;
import '../trend/tendency_profile.dart';
import '../users/known_followers.dart' show KnownFollowersView, rasqKnownFollowersProvider;
import '../users/user_menu_actions.dart';
import '../users/user_tab_view.dart';
import '../../shell/headers.dart';
import '../../text/inline_spans.dart';
import '../users/open_mention.dart';
import '../../shell/third_column.dart' show fowColumnOf;
import '../compose/compose_target.dart';
import '../compose/composer_sheet.dart';
import '../home/post_row.dart';
import '../post/post_menu.dart' show PostMenuPin;
import '../home/timeline_providers.dart';
import '../collections/rasq_collection_tile.dart';
import '../collections/rasq_collections.dart';
import '../custom/custom_profile.dart';
import '../theme/icon_theme/icon_theme_reader.dart' show iconThemeProvider;
import '../theme/theme_display.dart' show ThemeOrigin, ThemedSurface, watchThemeVisible, themeFollowBrightnessProvider;
import 'rasq_post_tile.dart';
import '../web/tile_link.dart';
import 'sns_tile_metadata.dart';

/// RASQ アカウントページ (D-270 / S-021)。
///
/// 上から: バナー / アイコン / 表示名・ハンドル / 自己紹介 / 場所・誕生日・登録した年月・リンク →
/// **SNS アカウントのタイル**(横に流れる。アカウント名 → サーバーのアイコン → サーバー名。タップで、ログイン中の SNS なら
/// アプリ内のユーザーページ、そうでなければブラウザ)→ タブ **投稿 / メディア / リスト / クリップ(どちらも第二期)/ プラグイン / レビュー** (D-277)。
/// 自分のページでは「編集」と、RASQ アカウントとしての投稿(第一期は 3 件まで)の作成 / 削除ができる。
class RasqAccountPageScreen extends ConsumerStatefulWidget {
  const RasqAccountPageScreen({super.key, required this.handle, this.fromSns});
  final String handle;

  /// SNS のヘッダーの手がかりから来たとき、見ていた SNS アカウント(`kind:instance:handle`、D-591)。このアカウントが
  /// それをつないで(公開ページに出して)いなければ、上に注意を出す(ハンドルはだれでもヘッダーに書けるため)。
  final String? fromSns;
  @override
  ConsumerState<RasqAccountPageScreen> createState() => _RasqAccountPageScreenState();
}

class _RasqAccountPageScreenState extends ConsumerState<RasqAccountPageScreen> {
  /// 投稿のタブ (D-878、SNS のユーザーページと同じ並び・同じ表示の設定)。ページ / リスト / クリップ / プラグイン / レビューはこの後ろ。
  static const _postTabs = [UserPostsFilter.posts, UserPostsFilter.replies, UserPostsFilter.quotes, UserPostsFilter.media];

  /// タブの一覧の位置(選んでいるタブをもう一度押したとき、いちばん上か)。
  final _nested = GlobalKey<NestedScrollViewState>();

  /// 並べ替え・絞り込みのパネルの指向性 / 刺激性に指が触れている間(タブの横のスワイプと戻るを止める)。
  final _chartHeld = ValueNotifier(false);

  /// タブごとの検索の語(保存しない)。
  final _queries = {for (final f in _postTabs) f: ValueNotifier('')};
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

  void _toast(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m)));
  }

  /// 再読み込み (D-899 → D-902: ヘッダーのボタンから、ヘッダーより上まで引っ張る / 投稿のタブの上のタイルへ):
  /// ページ(プロフィールと投稿)・公開したリスト / クリップ・フォローの状態を取り直す。取り直すあいだも今の中身は出したまま。
  Future<void> _reload() async {
    for (final kind in RasqCollectionKind.values) {
      ref.invalidate(accountRasqCollectionsProvider((handle: widget.handle, kind: kind)));
    }
    ref.invalidate(rasqFollowingProvider);
    try {
      final _ = await ref.refresh(rasqAccountPageProvider(widget.handle).future);
    } catch (e) {
      debugPrint('rasq page reload: $e');
    }
  }

  /// タブの名前(最初に開くタブの設定に持つ、D-902)。
  static final _tabIds = [for (final f in _postTabs) f.name, 'pages', 'lists', 'clips', 'plugins', 'reviews'];

  /// 「RASQ に投稿」= いつものコンポーザーを RASQ 指定で開く (D-275。SNS の投稿と同じ作り方: 注釈 / 公開範囲 / 投票 / 画像)。
  Future<void> _compose(RasqPostList posts) async {
    if (posts.posts.where((p) => p.rebroadedBy == null).length >= posts.limit) return _toast(context.l10n.profilePagePostLimit(posts.limit));
    await showComposer(ref, const ComposeNormal(), rasqTarget: true, column: fowColumnOf(context));
    if (mounted) ref.invalidate(rasqAccountPageProvider(widget.handle));
  }

  /// この人がつないでいる SNS アカウントのうち、見ている人のアカウントで操作できるもの (D-878)。同じ種類・同じサーバー
  /// ([sessionServing]。Bluesky はサーバーを問わない)。
  List<({RasqSnsTile tile, AccountSession session})> _targets(RasqPublicProfile? p) {
    if (p == null) return const [];
    final sessions = ref.read(usableSessionsProvider);
    return [
      for (final t in p.snsAccounts)
        if (sessionServing(sessions, t.kind, t.instance, preferKey: null) case final s?) (tile: t, session: s),
    ];
  }

  /// 「…」のメニュー (D-878、ユーザー指定 2026-12-10): SNS のユーザーページと同じ並び
  /// 「リンクをコピー / DM で送る / 投稿に貼る / Webブラウザで開く / リストに追加 / リノートをミュート / 他のアプリで共有 / RASQ リストに追加 /
  /// サーバー情報 / ミュート / ブロック / 報告」。D-897: 前は「リンクを送る」の下に入れ子(2 段目のドロップダウン)だった送り方と、
  /// SNS アカウントがいくつかあるときのサーバー情報を、1 段に平らに並べる。
  /// RASQ アカウントそのものには SNS の操作が無いので、リスト・ミュートなどは**つないでいる SNS アカウント**に向ける
  /// (見ている人のアカウントで届くものだけ。いくつかあれば、どれにするかを選ぶ)。自分のページでは SNS の操作を出さない。
  /// 固定した投稿の本文(転載禁止の表記を探す、D-894)。
  List<String> _pinnedTexts(({RasqPublicProfile profile, RasqPostList posts})? page, Uri? central, List<AccountSession> sessions) => page == null
      ? const []
      : [for (final e in rasqPageEntries(page.posts, central: central, sessions: sessions)) if (e.pinned) ...[?e.post.contentWarning, e.post.body]];

  Future<void> _showMenu(BuildContext anchor, RasqPublicProfile? profile, {required bool isMine, List<String> pinnedTexts = const []}) async {
    final url = TileLink.rasqAccount(ref, widget.handle).url;
    final box = anchor.findRenderObject()! as RenderBox;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    final l = context.l10n;
    final targets = isMine ? const <({RasqSnsTile tile, AccountSession session})>[] : _targets(profile);
    final registry = ref.read(pluginRegistryProvider);
    bool any(bool Function(SnsSession s) test) => targets.any((t) => test(registry.session(t.session)));
    final servers = [for (final t in profile?.snsAccounts ?? const <RasqSnsTile>[]) if (t.kind != SnsKind.bluesky.name) t];
    final rooms = url == null ? const <DmRoom>[] : (ref.read(dmRoomsProvider).value ?? const <DmRoom>[]);
    final choice = await _manager.showDropdown<String>(
      id: 'rasqPage.menu',
      anchor: rect,
      items: [
        if (url != null) ...[
          RasqDropdownItem(l.usersMenuCopyLink, 'copy'),
          if (rooms.isNotEmpty) RasqDropdownItem(l.profilePageMenuSendDm, 'dm'),
          RasqDropdownItem(l.profilePageMenuSendCompose, 'compose'),
          RasqDropdownItem(l.profilePageLinkExternalBrowser, 'browser'),
        ],
        // 自分のページ: 過去の投稿のアーカイブ (D-939)。
        if (isMine) RasqDropdownItem(l.profilePostArchiveMenu, 'archive'),
        if (any(snsSupportsLists)) RasqDropdownItem(l.usersMenuAddToList, 'list'),
        if (any((s) => s.supportsRenoteMute)) RasqDropdownItem(l.usersMenuRenoteMute, 'renoteMute'),
        if (profile != null && url != null) RasqDropdownItem(l.usersMenuShareExternal, 'shareExternal'),
        if (targets.isNotEmpty && ref.read(hasRasqAccountProvider)) RasqDropdownItem(l.usersMenuAddToRasqList, 'rasqList'),
        // サーバー情報: SNS アカウントが 1 つならそのまま、いくつかあればサーバーごとに並べる (D-897)。
        if (servers.length == 1) RasqDropdownItem(l.usersMenuServerInfo, 'server:${servers.single.key}')
        else
          for (final t in servers) RasqDropdownItem(l.profilePageMenuServerInfoOf(t.instance), 'server:${t.key}'),
        if (targets.isNotEmpty) ...[
          RasqDropdownItem(l.usersMenuMute, 'mute', accent: true),
          RasqDropdownItem(l.usersMenuBlock, 'block', destructive: true),
          RasqDropdownItem(l.usersMenuReport, 'report', destructive: true),
        ],
      ],
    );
    if (!mounted || choice == null) return;
    if (choice == 'archive') {
      await context.push('${Routes.settings}/rasq-archive');
      if (mounted) ref.invalidate(rasqAccountPageProvider(widget.handle));
      return;
    }
    if (choice.startsWith('server:')) {
      final key = choice.substring('server:'.length);
      final tile = servers.where((t) => t.key == key).firstOrNull;
      if (tile != null) await showServerInfoFow(ref, tile.instance);
      return;
    }
    switch (choice) {
      case 'copy' || 'dm' || 'compose' || 'browser':
        return _sendLink(rect, url!, choice, rooms);
      case 'shareExternal':
        // RASQ アカウントは SNS の人ではないので、SNS に問い合わせず手元のプロフィールと固定投稿で確かめる (D-894)。
        return showExternalProfileShare(
          ref,
          rasqProfileAsUser(profile!, url: url!),
          column: fowColumnOf(context),
          avatarRounded: readAvatarRounded(ref, profile.avatarUrl),
          verdict: isMine ? RepostVerdict.allowed : rasqProfileRepostVerdict(profile, pinnedTexts),
          // 宣伝文の帯の切り替え (D-978)。
          promo: true,
        );
    }
    // SNS の操作: できるアカウントだけから選び、そのサーバーでこの人を引いてから。
    final able = [
      for (final t in targets)
        if (switch (choice) { 'list' => snsSupportsLists(registry.session(t.session)), 'renoteMute' => registry.session(t.session).supportsRenoteMute, _ => true }) t,
    ];
    final tile = await _pickTile(rect, [for (final t in able) t.tile]);
    if (tile == null || !mounted) return;
    final target = able.firstWhere((t) => t.tile == tile);
    UserProfile? found;
    try {
      final host = tile.instance.toLowerCase() == target.session.account.instance.toLowerCase() ? null : tile.instance;
      found = await registry.session(target.session).userByHandle(tile.handle, host: host);
    } catch (e) {
      debugPrint('rasq page menu $choice → ${tile.key}: $e');
    }
    if (!mounted) return;
    if (found == null) return _toast(l.usersNotFoundOnAccount('${target.session.account}'));
    await runSnsUserAction(ref, action: choice, u: found.summary, acct: target.session.account.key, anchor: rect, toast: _toast);
  }

  /// つないでいる SNS アカウントから 1 つ(1 つだけならそれ)。
  Future<RasqSnsTile?> _pickTile(Rect anchor, List<RasqSnsTile> tiles) async {
    if (tiles.length <= 1) return tiles.firstOrNull;
    final key = await _manager.showDropdown<String>(id: 'rasqPage.menu.account', anchor: anchor, items: [for (final t in tiles) RasqDropdownItem(_snsLabel(t.key), t.key)]);
    return tiles.where((t) => t.key == key).firstOrNull;
  }

  /// リンクを送る (D-878): コピー / DM で送る / 投稿に貼る / ブラウザで開く。どれもメニューの 1 段目にある (D-897)。
  /// DM だけは、送るルームを選ぶ。
  Future<void> _sendLink(Rect anchor, Uri url, String how, List<DmRoom> rooms) async {
    final l = context.l10n;
    final column = fowColumnOf(context);
    switch (how) {
      case 'copy':
        await Clipboard.setData(ClipboardData(text: url.toString()));
        _toast(l.profilePageMenuLinkCopied);
      case 'browser':
        await launchUrl(url, mode: LaunchMode.externalApplication);
      case 'compose':
        await showComposer(ref, const ComposeNormal(), initialText: '$url', column: column);
      case 'dm':
        final id = await _manager.showDropdown<String>(id: 'rasqPage.menu.send.dm', anchor: anchor, items: [for (final r in rooms) RasqDropdownItem(r.peer.displayName.isEmpty ? '@${r.peer.handle}' : r.peer.displayName, r.id)]);
        final room = rooms.where((r) => r.id == id).firstOrNull;
        if (room != null) await showComposer(ref, ComposeDm(room), initialText: '$url', column: column);
    }
  }

  /// 選んでいるタブをもう一度押した: 一覧が下へ進んでいればいちばん上へ、上なら並べ替え・絞り込みの FOW (SNS のユーザーページと同じ)。
  Future<void> _onSelectedTabTap(int i, String label, List<RasqPageEntry> entries, bool hasPins) async {
    if (i >= _postTabs.length) return;
    final inner = _nested.currentState?.innerController;
    if (inner != null && inner.hasClients && inner.positions.any((x) => x.pixels > 0.5)) {
      await inner.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);
      return;
    }
    await _openTabView(i, label, entries, hasPins);
  }

  Future<void> _openTabView(int i, String label, List<RasqPageEntry> entries, bool hasPins) async {
    if (i >= _postTabs.length) return;
    if (_panel != null) {
      _manager.close(userTabViewPanelId);
      return;
    }
    final f = _postTabs[i];
    final shown = [for (final e in entries) if (e.inTab(f)) e.post];
    final panel = showUserTabViewPanel(
      context,
      ref,
      tab: f,
      tabLabel: label,
      query: _queries[f]!,
      chartHeld: _chartHeld,
      posts: () => shown,
      column: fowColumnOf(context),
      hasPinned: f == UserPostsFilter.posts && hasPins,
      // RASQ のリブロードと SNS のリノート / リポストが混ざるので、SNS に依らない呼び方。
      usesRenoteLabel: false,
    );
    _panel = panel;
    await panel;
    _panel = null;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;
    final page = ref.watch(rasqAccountPageProvider(widget.handle));
    final me = ref.watch(orgateAccountProvider).value;
    final isMine = me != null && me.handle.toLowerCase() == widget.handle.toLowerCase();
    // このページのテーマ: RASQ アカウントのアイコンに埋め込まれたテーマ(ユーザーページと同じ。持ち主は SNS の人ではないので author なし)。
    final avatar = page.value?.profile.avatarUrl;
    final iconSpec = avatar == null ? null : ref.watch(iconThemeProvider(avatar.toString())).value;
    final pageTheme = iconSpec != null && watchThemeVisible(ref, origin: ThemeOrigin.icon, spec: iconSpec) ? iconSpec : null;
    final central = ref.watch(centralBaseUrlProvider);
    final sessions = ref.watch(sessionsProvider).value?.sessions ?? const <AccountSession>[];
    return ThemedSurface(
      spec: pageTheme,
      followBrightness: ref.watch(themeFollowBrightnessProvider),
      child: Scaffold(
      appBar: RasqPageHeader(
        title: '@${widget.handle}',
        // ヘッダーには「…」だけ (D-902)。「編集」はフォローの位置へ、再読み込みは引っ張る / タブの上のタイルへ移した。
        actions: [
          if (central != null)
            Builder(builder: (anchor) => RasqIconButton(
              key: const ValueKey('rasqPage.more'),
              icon: Icons.more_horiz,
              tooltip: MaterialLocalizations.of(anchor).moreButtonTooltip,
              onPressed: () => _showMenu(anchor, page.value?.profile, isMine: isMine, pinnedTexts: _pinnedTexts(page.value, central, sessions)),
            )),
        ],
      ),
      floatingActionButton: isMine && page.hasValue
          // 「RASQ に投稿」→「+」(ホバーで「ブロードする」、D-902)。
          ? FloatingActionButton(key: const ValueKey('rasqPage.compose'), heroTag: 'fab.rasqPage', tooltip: l10n.profilePageBroad, onPressed: () => _compose(page.value!.posts), child: const Icon(Icons.add))
          : null,
      body: page.when(
        loading: () => const RasqLoading(),
        error: (e, _) => Padding(
          padding: const EdgeInsets.all(RasqSpacing.page),
          child: Text(e is OrgateException && e.code.code == '404' ? l10n.profilePageNotFound(widget.handle) : l10n.profilePageLoadFailed('${e is OrgateException ? e.message : e}'), style: RasqTypography.bodySmall.copyWith(color: scheme.onSurfaceVariant)),
        ),
        data: (d) {
          final entries = rasqPageEntries(d.posts, central: central, sessions: sessions);
          final hasPins = entries.any((e) => e.pinned);
          final labels = [l10n.profilePageTabPosts, l10n.usersPageTabReplies, l10n.usersPageTabQuotes, l10n.profilePageTabMedia, l10n.profilePageTabPages, l10n.profilePageTabLists, l10n.profilePageTabClips, l10n.profilePageTabPlugins, l10n.profilePageTabReviews];
          final views = ref.watch(settingsAreaProvider(userPageTabsKvArea)).value ?? const <String, Object?>{};
          void reload() => ref.invalidate(rasqAccountPageProvider(widget.handle));
          Future<void> openEdit() async {
            await context.push('${Routes.settings}/rasq-profile');
            if (mounted) ref.invalidate(rasqAccountPageProvider(widget.handle));
          }
          return ListenableBuilder(
            listenable: Listenable.merge([_chartHeld, ..._queries.values]),
            builder: (context, _) {
              final held = _chartHeld.value;
              final tabSet = watchUserPageTabs(ref, 'rasq', _tabIds);
              // 選んでいるタブの ∨ = 並べ替え・絞り込み(投稿のタブだけ)。変えているタブは名前の右肩に点。
              final allViews = <Widget>[

                    for (final f in _postTabs)
                      _RasqPostsTab(
                        filter: f,
                        posts: d.posts,
                        entries: entries,
                        query: _queries[f]!,
                        isMine: isMine,
                        snsLinked: d.profile.snsAccounts.isNotEmpty,
                        onChanged: reload,
                        onReload: _reload,
                        onOpenSnsPostsSettings: () async {
                          await context.push('${Routes.settings}/rasq-profile');
                          reload();
                        },
                      ),
                    // カスタムプラグイン (D-357): 置いたページ。
                    CustomProfilePagesTab(handle: widget.handle, accountId: d.profile.id, isMine: isMine),
                    _CollectionsTab(handle: widget.handle, kind: RasqCollectionKind.list, isMine: isMine),
                    _CollectionsTab(handle: widget.handle, kind: RasqCollectionKind.clip, isMine: isMine),
                    _PluginsTab(profile: d.profile, reviews: false),
                    _PluginsTab(profile: d.profile, reviews: true),
              ];
              final allTabs = [
                for (final (i, f) in _postTabs.indexed) RasqTabItem(labels[i], dot: !UserTabView.fromJson(views[f.name]).isDefault || _queries[f]!.value.trim().isNotEmpty),
                for (final label in labels.skip(_postTabs.length)) RasqTabItem(label, chevron: false),
              ];
              // 出さないタブ (D-930): 歯車の FOW で選ぶ。以下の i は元の並びの番号([shown] で引き直す)。
              final shown = tabSet.visible;
              final tabs = [for (final i in shown) allTabs[i]];
              return PopScope(
                canPop: !held,
                child: RasqCollapsibleTabScaffold(
                  nestedScrollKey: _nested,
                  // 最初に開くタブ (D-902) と、ヘッダーより上まで引っ張ったときの再読み込み。
                  initialIndex: tabSet.initial,
                  onRefresh: _reload,
                  tabViewPhysics: held ? const NeverScrollableScrollPhysics() : null,
                  header: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (widget.fromSns != null && !d.profile.snsAccounts.any((t) => t.key.toLowerCase() == widget.fromSns!.toLowerCase()))
                      design.RasqNotice.warning(
                        key: const ValueKey('rasqPage.headerHint.unlinked'),
                        title: l10n.headerHintUnlinkedTitle,
                        text: l10n.headerHintUnlinkedText(_snsLabel(widget.fromSns!)),
                      ),
                    _Header(
                      profile: d.profile,
                      // 「〇〇さんと〇〇さん、他 N 人以上にフォローされています」(D-950)。自分のページとログインしていないときは出さない。
                      knownFollowers: isMine || me == null ? null : KnownFollowersView(known: ref.watch(rasqKnownFollowersProvider(d.profile.handle)).value, onTap: () => context.pushRasqFollows(d.profile.handle, followers: true)),
                      // フォロー (D-896): ほかの人の RASQ アカウントを、RASQ アカウントでログインして見ているとき。
                      // 自分のページでは同じ位置に「編集」(D-902、前はヘッダー)。
                      action: isMine
                          ? OutlinedButton(key: const ValueKey('rasqPage.edit'), onPressed: openEdit, style: OutlinedButton.styleFrom(minimumSize: const Size(0, 32), padding: const EdgeInsets.symmetric(horizontal: 14)), child: Text(l10n.profilePageEdit))
                          : me != null
                              ? _RasqFollowButton(accountId: d.profile.id, handle: d.profile.handle)
                              : null,
                    ),
                  ]),
                  tabs: RasqTabs(
                    items: tabs,
                    onSelectedTabTap: (v, _) => _onSelectedTabTap(shown[v], labels[shown[v]], entries, hasPins),
                    onTabLongPress: (v) => _openTabView(shown[v], labels[shown[v]], entries, hasPins),
                    trailing: UserPageDefaultTabButton(page: 'rasq', ids: _tabIds, labels: labels, canHide: true),
                  ),
                  tabViews: [for (final i in shown) allViews[i]],
                ),
              );
            },
          );
        },
      ),
    ),
    );
  }
}

/// RASQ アカウントを、SNS の人の形に(「他のアプリで共有」の見本と文面に使う、D-878)。プロフィールの URL はこのページ。
/// RASQ アカウントのプロフィール(名前・自己紹介・リンクの名前)と固定投稿 [pinned] に使用・転載禁止の表記があるか (D-894)。
RepostVerdict rasqProfileRepostVerdict(RasqPublicProfile p, List<String> pinned) =>
    [p.displayName, p.bio, for (final l in p.links) l.label, ...pinned].any(prohibitsReposting) ? RepostVerdict.prohibited : RepostVerdict.allowed;

UserProfile rasqProfileAsUser(RasqPublicProfile p, {required Uri url}) => UserProfile(
      summary: UserSummary(
        id: 'rasq:${p.id}',
        account: AccountId(kind: SnsKind.other, instance: rasqPostInstance, handle: p.handle),
        displayName: p.displayName.isEmpty ? p.handle : p.displayName,
        avatarUrl: p.avatarUrl,
      ),
      bannerUrl: p.bannerUrl,
      description: p.bio.isEmpty ? null : p.bio,
      createdAt: p.createdAt,
      profileUrl: url,
    );

/// ページの投稿 1 件 (D-878): RASQ の投稿か、つないでいる SNS アカウントの投稿(連動投稿、S-027)のどちらか。
/// [post] = 絞り込み・並べ替え([applyUserTabView])と小表示に使う形。
@immutable
class RasqPageEntry {
  const RasqPageEntry({this.rasq, this.sns, required this.pinned, required this.post});
  final RasqAccountPost? rasq;
  final RasqSnsPost? sns;
  final bool pinned;
  final Post post;

  bool get isReply => rasq != null ? rasq!.isReply : post.replyToId != null;
  bool get isQuote => rasq != null ? (rasq!.isQuote || rasq!.quote != null) : post.quote != null;
  bool get hasMedia => rasq != null ? rasq!.images.isNotEmpty : post.media.isNotEmpty;

  /// リブロード / リノート(ほかの人の投稿を流しているだけの行)。
  bool get isRepost => rasq != null ? rasq!.rebroadedBy != null : post.repostedBy != null;

  /// タブに入るか。SNS のユーザーページと同じ分け方 (D-069): 投稿 = 返信でも引用でもないもの(リブロード / リノートは残す)、
  /// 返信 / 引用はそれぞれのタブ、メディア = 自分の投稿で添付のあるもの(リブロード / リノートした他人の投稿のメディアは並べない。
  /// 前のメディアのグリッドと同じ)。RASQ の投稿も連動投稿も同じに分ける。
  bool inTab(UserPostsFilter f) => switch (f) {
        UserPostsFilter.posts => !isReply && !isQuote,
        UserPostsFilter.replies || UserPostsFilter.withReplies => isReply,
        UserPostsFilter.quotes => isQuote,
        UserPostsFilter.media => hasMedia && !isRepost,
      };
}

/// ページの投稿の並び([orderAccountPosts]: 固定 → 残りを新しい順)を、タブと表示の設定に掛けられる形に。
List<RasqPageEntry> rasqPageEntries(RasqPostList list, {Uri? central, List<AccountSession> sessions = const []}) => [
      for (final e in orderAccountPosts(list))
        RasqPageEntry(
          rasq: e.rasq,
          sns: e.sns,
          pinned: e.pinned,
          post: e.rasq != null ? _rasqFilterPost(e.rasq!, central) : e.sns!.toPost(viewer: sessionServing(sessions, e.sns!.kind, e.sns!.instance, preferKey: e.sns!.accountKey)?.account),
        ),
    ];

/// RASQ の投稿の、絞り込み用の形: リブロード(= リノートと同じ扱い)と引用元も写す。
Post _rasqFilterPost(RasqAccountPost p, Uri? central) {
  final base = p.toPost(central: central);
  final by = p.rebroadedBy;
  return Post(
    id: base.id,
    url: base.url,
    account: base.account,
    author: base.author,
    createdAt: base.createdAt,
    body: base.body,
    contentWarning: base.contentWarning,
    visibility: base.visibility,
    reactions: base.reactions,
    reactionAcceptance: base.reactionAcceptance,
    counts: base.counts,
    replyToId: base.replyToId,
    media: base.media,
    repostedBy: by == null ? null : UserSummary(id: 'rasq:${by.id}', account: AccountId(kind: SnsKind.other, instance: rasqPostInstance, handle: by.handle), displayName: by.label, avatarUrl: by.avatarUrl),
    quote: p.quote?.toPost(central: central),
  );
}

/// `kind:instance:handle` → 画面に出す `@handle@instance`。
String _snsLabel(String key) {
  final p = key.split(':');
  return p.length < 3 ? key : '@${p.sublist(2).join(':')}@${p[1]}';
}

/// 公開した RASQ リスト / RASQ クリップ (D-343/D-344、S-042)。タイルを縦に並べて、「見てみる」でそのページへ。
class _CollectionsTab extends ConsumerWidget {
  const _CollectionsTab({required this.handle, required this.kind, required this.isMine});
  final String handle;
  final RasqCollectionKind kind;
  final bool isMine;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(accountRasqCollectionsProvider((handle: handle, kind: kind)));
    final isList = kind == RasqCollectionKind.list;
    return list.when(
      loading: () => const RasqLoading(),
      error: (_, _) => _message(context, context.l10n.profilePageLoadFailedShort),
      data: (items) {
        if (items.isEmpty) {
          return _message(
            context,
            isMine
                ? (isList ? context.l10n.profilePageListsEmptyMine : context.l10n.profilePageClipsEmptyMine)
                : (isList ? context.l10n.profilePageListsEmpty : context.l10n.profilePageClipsEmpty),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(RasqSpacing.page),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(height: RasqSpacing.sm),
          itemBuilder: (_, i) => RasqCollectionTile(collection: items[i], onOpen: () => context.push(Routes.rasqCollection(items[i].code ?? items[i].id))),
        );
      },
    );
  }
}

Widget _message(BuildContext context, String text) => ListView(padding: const EdgeInsets.all(RasqSpacing.page), children: [Text(text, style: RasqTypography.bodySmall.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant))]);

/// RASQ アカウントのフォロー / フォロー解除 (D-896、Central `PUT/DELETE /me/following/{accountId}`)。SNS のフォローとは別。
class _RasqFollowButton extends ConsumerStatefulWidget {
  const _RasqFollowButton({required this.accountId, required this.handle});
  final String accountId;
  final String handle;
  @override
  ConsumerState<_RasqFollowButton> createState() => _RasqFollowButtonState();
}

class _RasqFollowButtonState extends ConsumerState<_RasqFollowButton> {
  bool _busy = false;

  /// 押した直後の見た目(取り直しが返るまで)。
  bool? _pending;

  Future<void> _toggle(bool following) async {
    final api = ref.read(rasqAccountPageApiProvider);
    if (api == null) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l10n = context.l10n;
    setState(() {
      _busy = true;
      _pending = !following;
    });
    try {
      await api.setFollowing(widget.accountId, !following);
      ref.invalidate(rasqFollowingProvider);
      // AsTell の参加ポリシー / VC ホームの「フォロー中」も同じフォローを読む。
      ref.invalidate(astellFollowingProvider);
      // フォロワーの数も変わる (D-902)。
      ref.invalidate(rasqAccountPageProvider(widget.handle));
      await ref.read(rasqFollowingProvider.future);
    } catch (e) {
      messenger?.showSnackBar(SnackBar(content: Text(l10n.profilePageFollowFailed(e is OrgateException ? e.message : '$e'))));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _pending = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = ref.watch(rasqFollowingProvider);
    final following = _pending ?? state.value?.contains(widget.accountId) ?? false;
    final onPressed = _busy || !state.hasValue ? null : () => _toggle(following);
    return following
        ? OutlinedButton(key: const ValueKey('rasqPage.follow'), onPressed: onPressed, child: Text(l10n.profilePageFollowing))
        : FilledButton(key: const ValueKey('rasqPage.follow'), onPressed: onPressed, child: Text(l10n.profilePageFollow));
  }
}

class _Header extends ConsumerWidget {
  const _Header({required this.profile, this.action, this.knownFollowers});
  final RasqPublicProfile profile;

  /// フォロー中 / フォロワーの下の行 (D-950)。
  final Widget? knownFollowers;

  /// 名前の右(フォローのボタン、D-896)。
  final Widget? action;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rounded = watchAvatarRounded(ref, profile.avatarUrl);
    final scheme = Theme.of(context).colorScheme;
    final p = profile;
    final muted = RasqTypography.bodySmall.copyWith(color: scheme.onSurfaceVariant);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // アイコンはバナーの下に少しはみ出して見せるが、押せる範囲は Stack の中だけなので、Stack をアイコンの下まで広げる
      // (D-878: 前はアイコンの下半分が押せず、全画面にならないことがあった)。
      Stack(clipBehavior: Clip.none, children: [
        const SizedBox(height: 152, width: double.infinity),
        SizedBox(
          height: 120,
          width: double.infinity,
          child: p.bannerUrl == null
              ? ColoredBox(color: scheme.surfaceContainerHighest)
              : InkWell(
                  key: const ValueKey('rasqPage.banner'),
                  onTap: () => context.openImage(p.bannerUrl!, title: p.displayName.isEmpty ? p.handle : p.displayName),
                  child: Image.network(webHtmlElementStrategy: rasqWebImageStrategy, p.bannerUrl.toString(), fit: BoxFit.cover, errorBuilder: (_, _, _) => ColoredBox(color: scheme.surfaceContainerHighest)),
                ),
        ),
        Positioned(
          left: RasqSpacing.page,
          bottom: 0,
          child: DecoratedBox(
            // 縁の形もアイコンに合わせる(テーマの「角丸の枠」)。
            decoration: rounded
                ? BoxDecoration(borderRadius: BorderRadius.circular(72 * 0.2 + 3), border: Border.all(color: scheme.surface, width: 3))
                : BoxDecoration(shape: BoxShape.circle, border: Border.all(color: scheme.surface, width: 3)),
            child: RasqAvatar(
              key: const ValueKey('rasqPage.avatar'),
              imageUrl: p.avatarUrl,
              size: 72,
              rounded: rounded,
              fallbackLabel: p.displayName.isEmpty ? p.handle : p.displayName,
              onTap: p.avatarUrl == null ? null : () => context.openImage(p.avatarUrl!, title: p.displayName.isEmpty ? p.handle : p.displayName),
            ),
          ),
        ),
      ]),
      const SizedBox(height: 8),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.displayName.isEmpty ? p.handle : p.displayName, key: const ValueKey('rasqPage.name'), style: RasqTypography.title),
                Row(children: [Flexible(child: Text('@${p.handle}', style: muted, overflow: TextOverflow.ellipsis)), const SizedBox(width: 6), const RasqBrandIcon(size: 14)]),
              ]),
            ),
            if (action != null) ...[const SizedBox(width: RasqSpacing.sm), action!],
          ]),
          if (p.bio.isNotEmpty) Padding(padding: const EdgeInsets.only(top: RasqSpacing.sm), child: SelectionArea(
                child: ContentMenuArea(child: RasqRichText(
                  // 自己紹介のリンク・@メンション・#タグ (D-658。前は素の文字で、どれも押せなかった)。
                  // `@name` は RASQ アカウント、`@name@host` はその SNS の人。
                  InlineSpans.parse(
                    p.bio,
                    emojis: ref.watch(emojiCacheProvider),
                    onLink: (u) => launchUrl(u, mode: LaunchMode.externalApplication),
                    onMention: (handle, host) => host == null
                        ? context.pushRasqAccount(handle)
                        : openMention(context, ref, handle: handle, host: host, account: ref.read(currentAccountProvider)?.key),
                    onHashtag: (t) => context.pushTrend(t),
                  ),
                  key: const ValueKey('rasqPage.bio'),
                )),
              ),
            ),
          const SizedBox(height: RasqSpacing.sm),
          Wrap(spacing: 14, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (p.location.isNotEmpty) _Meta(Icons.place_outlined, p.location),
            if (p.birthday.isNotEmpty) _Meta(Icons.cake_outlined, p.birthday),
            if (p.createdAt != null) _Meta(Icons.calendar_today_outlined, context.l10n.profilePageSince(RasqDateFormat.yearMonth(p.createdAt!))),
            for (final l in p.links)
              InkWell(
                onTap: () => launchUrl(l.url, mode: LaunchMode.externalApplication),
                child: _Meta(Icons.link, l.label.isEmpty ? l.url.host : l.label, color: scheme.primary),
              ),
            // 確かめた Keybase (D-313)。タップで Keybase のプロフィール。
            if (p.keybase != null)
              InkWell(
                key: const ValueKey('rasqPage.keybase'),
                onTap: () => launchUrl(p.keybase!.profileUrl, mode: LaunchMode.externalApplication),
                child: _Meta(Icons.key_outlined, 'Keybase: @${p.keybase!.username}', color: scheme.primary),
              ),
          ]),
          // フォロー / フォロワーの数 (D-902、Central S-154)。RASQ アカウントどうしのフォロー。押すと一覧 (D-929、S-159)。
          if (p.followingCount != null || p.followerCount != null)
            Padding(
              padding: const EdgeInsets.only(top: RasqSpacing.sm),
              child: Row(key: const ValueKey('rasqPage.counts'), children: [
                if (p.followingCount case final n?) _Count(key: const ValueKey('rasqPage.count.following'), n: n, label: context.designL10n.designFollowing, onTap: () => context.pushRasqFollows(p.handle, followers: false)),
                if (p.followingCount != null && p.followerCount != null) const SizedBox(width: 16),
                if (p.followerCount case final n?) _Count(key: const ValueKey('rasqPage.count.followers'), n: n, label: context.designL10n.designFollowers, onTap: () => context.pushRasqFollows(p.handle, followers: true)),
              ]),
            ),
          if (knownFollowers case final k?) Padding(padding: const EdgeInsets.only(top: RasqSpacing.sm), child: k),
        ]),
      ),
      // ── SNS アカウントのタイル(横に流れる)──
      if (p.snsAccounts.isNotEmpty)
        SizedBox(
          height: 56,
          child: ListView.separated(
            key: const ValueKey('rasqPage.tiles'),
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page, vertical: RasqSpacing.sm),
            itemCount: p.snsAccounts.length,
            separatorBuilder: (_, _) => const SizedBox(width: RasqSpacing.sm),
            itemBuilder: (_, i) {
              final tile = p.snsAccounts[i];
              final link = TileLink.account(tile);
              return RasqSnsTileChip(
                tile: tile,
                onTap: () => link.open(context),
                onLongPress: (anchor) => link.choose(anchor),
              );
            },
          ),
        )
      else
        const SizedBox(height: RasqSpacing.sm),
    ]);
  }
}

/// 数と名前(SNS のユーザーページのフォロー / フォロワーと同じ見た目)。
class _Count extends StatelessWidget {
  const _Count({super.key, required this.n, required this.label, this.onTap});
  final int n;
  final String label;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(RasqSizes.radiusSm),
        child: Row(mainAxisSize: MainAxisSize.min, children: [Text('$n', style: RasqTypography.displayName), const SizedBox(width: 4), Text(label, style: RasqTypography.bodySmall)]),
      );
}

class _Meta extends StatelessWidget {
  const _Meta(this.icon, this.text, {this.color});
  final IconData icon;
  final String text;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 14, color: c), const SizedBox(width: 3), Text(text, style: RasqTypography.bodySmall.copyWith(color: c))]);
  }
}

/// SNS アカウントのタイル: 角丸の中に アカウント名 → サーバーのアイコン → サーバー名。
class RasqSnsTileChip extends ConsumerWidget {
  const RasqSnsTileChip({super.key, required this.tile, this.onTap, this.onLongPress, this.dimmed = false});
  final RasqSnsTile tile;
  final VoidCallback? onTap;
  final ValueChanged<BuildContext>? onLongPress;

  /// 編集画面で「いまは出ていない」ことを示す。
  final bool dimmed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final server = tile.serverIconUrl == null || (tile.serverName?.trim().isEmpty ?? true) ? watchSnsTileServer(ref, tile) : null;
    final serverIcon = tile.serverIconUrl ?? server?.iconUrl;
    final serviceIcon = snsTileServiceIcon(tile);
    final avatar = serviceIcon == null ? null : watchSnsTileAvatar(ref, tile);
    return Opacity(
      opacity: dimmed ? 0.45 : 1,
      child: Material(
        color: scheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: scheme.outlineVariant)),
        clipBehavior: Clip.antiAlias,
        child: Builder(builder: (anchor) => InkWell(
          key: ValueKey('rasqPage.tile.${tile.kind}:${tile.instance}:${tile.handle}'),
          onTap: onTap,
          onLongPress: onLongPress == null ? null : () => onLongPress!(anchor),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (avatar != null) ...[
                RasqAvatar(imageUrl: avatar, size: 22, fallbackLabel: tile.label),
                const SizedBox(width: 6),
              ],
              Text(tile.label, style: RasqTypography.bodySmall.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(width: 8),
              if (serverIcon != null)
                ClipRRect(borderRadius: BorderRadius.circular(4), child: Image.network(webHtmlElementStrategy: rasqWebImageStrategy, serverIcon.toString(), width: 18, height: 18, fit: BoxFit.cover, errorBuilder: (_, _, _) => Icon(Icons.dns_outlined, size: 16, color: scheme.onSurfaceVariant)))
              else
                serviceIcon ?? Icon(Icons.dns_outlined, size: 16, color: scheme.onSurfaceVariant),
              const SizedBox(width: 4),
              Text(snsTileServerName(tile, server), style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
              // 持ち主の確認が済んだアカウント (D-313)。
              if (tile.verified) ...[
                const SizedBox(width: 4),
                Tooltip(
                  message: tile.verifiedLabel,
                  child: Icon(Icons.verified, key: ValueKey('rasqPage.tile.verified.${tile.key}'), size: 14, color: scheme.primary, semanticLabel: tile.verifiedLabel),
                ),
              ],
            ]),
          ),
        )),
      ),
    );
  }
}

/// 投稿 / 返信 / 引用 / メディアのタブ (D-878)。RASQ の投稿と、つないでいる SNS アカウントの投稿(連動投稿)を混ぜて、
/// SNS のユーザーページと同じ表示の設定(並べ替え・表示・指向性 / 刺激性・検索、D-514 / D-877)を掛ける。固定は投稿のタブの上に。
class _RasqPostsTab extends ConsumerWidget {
  const _RasqPostsTab({required this.filter, required this.posts, required this.entries, required this.query, required this.isMine, required this.onChanged, required this.onReload, this.snsLinked = false, this.onOpenSnsPostsSettings});

  /// いちばん上の「新しい投稿を読み込む」(D-902)。
  final Future<void> Function() onReload;
  final UserPostsFilter filter;
  final RasqPostList posts;
  final List<RasqPageEntry> entries;
  final ValueListenable<String> query;
  final bool isMine;

  /// ページに SNS アカウントのタイルが出ているか。
  final bool snsLinked;

  /// SNS の投稿を出す設定(アクセストークンを預けるスイッチ、S-027)の画面を開く。
  final VoidCallback? onOpenSnsPostsSettings;

  /// 投稿が変わった / 消えた(ページを取り直す)。
  final VoidCallback onChanged;

  /// 固定の入り切り (S-027)。5 件まで。投稿の … のメニューから (D-423)。
  Future<void> _togglePin(BuildContext context, WidgetRef ref, RasqPin pin) async {
    final api = ref.read(rasqAccountPageApiProvider);
    if (api == null) return;
    final l10n = context.l10n;
    final has = posts.pins.contains(pin);
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    if (!has && posts.pins.length >= rasqMaxPins) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.profilePagePinLimit(rasqMaxPins))));
      return;
    }
    try {
      await api.setPins(has ? [for (final p in posts.pins) if (p != pin) p] : [pin, ...posts.pins]);
      onChanged();
    } on OrgateException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.profilePagePinFailed(e.message))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final caption = RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant);
    final l10n = context.l10n;
    // 見ている人が、同じサーバーにアカウントを持っていれば、そのアカウントで SNS の投稿にリアクションなどができる (S-027)。
    final sessions = ref.watch(sessionsProvider).value?.sessions ?? const <AccountSession>[];
    final view = watchUserTabView(ref, filter);
    final base = view.limitsDirection || view.limitsStimulus || view.sort == UserTabSort.tendency ? ref.watch(tendencyProfileProvider).value : null;
    final isPosts = filter == UserPostsFilter.posts;
    // 固定された投稿の印。固定する / 外すは、投稿の … のメニュー (D-423)。
    Widget pinnedMark(RasqPin pin) => Padding(
          key: ValueKey('rasqPage.pinned.${pin.source}.${pin.ref}'),
          padding: const EdgeInsets.fromLTRB(RasqSpacing.page, 6, RasqSpacing.page, 0),
          child: Row(children: [Icon(Icons.push_pin, size: 14, color: scheme.onSurfaceVariant), const SizedBox(width: 4), Text(l10n.profilePagePinned, style: caption)]),
        );
    Future<void> Function() toggle(RasqPin pin) => () => _togglePin(context, ref, pin);
    final intro = <Widget>[
      UserPageReloadTile(key: ValueKey('rasqPage.reloadTile.${filter.name}'), onLoad: onReload),
      if (isPosts && isMine)
        Padding(
          padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, 0),
          child: Text(rasqDetail(context, l10n.profilePagePostsNote(posts.limit, posts.posts.where((p) => p.rebroadedBy == null).length), l10n.profilePagePostsNoteDetail(posts.limit, posts.posts.where((p) => p.rebroadedBy == null).length)), key: const ValueKey('rasqPage.posts.note'), style: caption),
        ),
      // 自分のページで、SNS アカウントはつないであるのに、その投稿が 1 件も出ていない (D-316): トークンを預けていない
      // (か、取れていない)。「投稿が出ない」と見えるので、預ける画面への入口を出す。ほかの人が見るときは出さない。
      if (isPosts && isMine && snsLinked && posts.snsPosts.isEmpty)
        Container(
          key: const ValueKey('rasqPage.posts.snsHint'),
          margin: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, 0),
          padding: const EdgeInsets.all(RasqSpacing.sm),
          decoration: BoxDecoration(color: scheme.surfaceContainerLow, borderRadius: BorderRadius.circular(RasqSizes.radiusSm), border: Border.all(color: scheme.outlineVariant)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l10n.profilePageSnsHintTitle, style: RasqTypography.bodySmall.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(rasqDetail(context, l10n.profilePageSnsHint, l10n.profilePageSnsHintDetail), style: caption),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                key: const ValueKey('rasqPage.posts.snsHint.open'),
                onPressed: onOpenSnsPostsSettings,
                icon: const Icon(Icons.tune, size: 16),
                label: Text(l10n.profilePageSnsHintOpen),
              ),
            ),
          ]),
        ),
    ];
    void open(RasqPageEntry e) {
      if (e.rasq != null) {
        context.pushRasqPost(e.rasq!.id);
        return;
      }
      final mine = sessionServing(sessions, e.sns!.kind, e.sns!.instance, preferKey: e.sns!.accountKey);
      if (mine != null) {
        context.pushPost(e.post);
      } else if (e.post.url case final url?) {
        launchUrl(url, mode: LaunchMode.externalApplication);
      }
    }

    return ValueListenableBuilder<String>(
      valueListenable: query,
      builder: (context, q, _) {
        // 固定は投稿のタブだけ、上に(絞るだけで並べ替えない)。残りはタブで分けてから、表示の設定を掛ける。
        final pinnedEntries = isPosts ? [for (final e in entries) if (e.pinned) e] : const <RasqPageEntry>[];
        final rest = [for (final e in entries) if (!(isPosts && e.pinned) && e.inTab(filter)) e];
        final byPost = Map<Post, RasqPageEntry>.identity()..addAll({for (final e in [...pinnedEntries, ...rest]) e.post: e});
        final shownPins = [for (final p in view.visiblePins(applyUserTabView([for (final e in pinnedEntries) e.post], view, query: q, base: base, sorted: false))) byPost[p]!];
        final shown = [...shownPins, for (final p in applyUserTabView([for (final e in rest) e.post], view, query: q, base: base)) byPost[p]!];
        final empty = pinnedEntries.isEmpty && rest.isEmpty;
        return ListView(key: ValueKey('rasqPage.posts.${filter.name}'), padding: const EdgeInsets.only(bottom: 96), children: [
          ...intro,
          if (empty)
            Padding(
              padding: const EdgeInsets.all(RasqSpacing.page),
              child: Text(switch (filter) { UserPostsFilter.posts => l10n.profilePageNoPostsYet, UserPostsFilter.media => l10n.profilePageNoMediaYet, _ => l10n.usersPostsEmpty }, style: RasqTypography.bodySmall.copyWith(color: scheme.onSurfaceVariant)),
            )
          else if (shown.isEmpty)
            RasqEmptyView(key: const ValueKey('rasqPage.tabView.empty'), title: l10n.userPageViewEmptyTitle, hint: l10n.userPageViewEmptyHint)
          // 表示モード (D-983): 会話のまとまり / 投稿した人。ユーザーページ・ホームの TL のタブと同じ部品。
          else if (view.display != TlDisplayMode.timeline)
            TlPostsDisplay(key: ValueKey('rasqPage.display.${view.display.name}'), posts: [for (final e in shown) e.post], mode: view.display, scrollable: false, kind: TimelineKind.home),
          if (view.display == TlDisplayMode.timeline)
          for (final e in shown) ...[
            if (isPosts && e.pinned) pinnedMark(e.rasq != null ? (source: 'rasq', ref: e.rasq!.id) : e.sns!.pin),
            // ダイジェスト (D-514) = 小表示(D-156 のインラインフレーム)。
            if (view.digest) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page, vertical: RasqSpacing.xs),
                child: InlinePostFrame(key: ValueKey('rasqPage.digest.${e.post.id}'), post: e.post, onTap: () => open(e)),
              ),
              const Divider(),
            ] else if (e.rasq != null)
              RasqPostTileView(
                post: e.rasq!,
                onChanged: onChanged,
                onOpen: () => open(e),
                pinned: isPosts && e.pinned,
                // 固定できるのは、自分の投稿そのもの(リブロードとして出ている行は固定しない)。
                onTogglePin: isMine && (e.pinned || (e.rasq!.rebroadedBy == null && !e.rasq!.isReply)) ? toggle((source: 'rasq', ref: e.rasq!.id)) : null,
              )
            else ...[
              _SnsPostRow(key: ValueKey('rasqPage.sns.${filter.name}.${e.sns!.pin.ref}'), post: e.sns!, sessions: sessions, menuPin: isMine ? (pinned: e.pinned, toggle: toggle(e.sns!.pin)) : null),
              const Divider(),
            ],
          ],
        ]);
      },
    );
  }
}

/// アカウントページに出る SNS の投稿 (S-027)。SNS の投稿と同じ行 ([PostRow]) で描く。
/// **見ている人が、同じ種類・同じサーバーのアカウントを持っていれば**、そのアカウントのセッションでリアクション / リノートなどができる
/// (投稿の id が、そのサーバーの中でそのまま通じるため)。持っていなければ、読むだけ(タップで、その SNS のページを開く)。
class _SnsPostRow extends ConsumerWidget {
  const _SnsPostRow({super.key, required this.post, required this.sessions, this.menuPin});
  final RasqSnsPost post;
  final List<AccountSession> sessions;

  /// … のメニューの「固定する / 固定を外す」(D-423。自分のページだけ)。
  final PostMenuPin? menuPin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 投稿した本人のアカウントがこの端末にあればそれ(自分の投稿 = 自分のメニュー)。Bluesky はサーバーを問わない (D-423)。
    final mine = sessionServing(sessions, post.kind, post.instance, preferKey: post.accountKey);
    final p = post.toPost(viewer: mine?.account);
    final session = mine == null ? null : ref.watch(sessionForAccountProvider(mine.account.key));
    return PostRow(
      post: p,
      menuPin: menuPin,
      actions: session?.actions ?? const [],
      onAction: (a, {args = const {}}) => ref.read(timelineProvider(TimelineKind.home).notifier).perform(p, a, args: args),
      // その SNS のアカウントが無ければ、アイコン / 名前もブラウザで (D-469。アプリ内のページは現在のアカウントで引いて「存在しない」になる)。
      onAuthorTap: mine != null
          ? null
          : () {
              final url = snsProfileUrlOf(p.author);
              if (url != null) launchUrl(url, mode: LaunchMode.externalApplication);
            },
      onTap: mine != null
          ? () => context.pushPost(p)
          : () {
              final url = p.url;
              if (url != null) launchUrl(url, mode: LaunchMode.externalApplication);
            },
    );
  }
}

class _PluginsTab extends StatelessWidget {
  const _PluginsTab({required this.profile, required this.reviews});
  final RasqPublicProfile profile;

  /// false = 「プラグイン」タブ(公開したもの)/ true = 「レビュー」タブ(レビューしたもの)。D-277 で 2 つに分けた。
  final bool reviews;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget tile(RasqPagePlugin g) => RasqListTile(
          key: ValueKey('rasqPage.plugin.${g.id}.${g.rating == null ? 'pub' : 'rev'}'),
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: g.iconUrl == null
                ? Container(width: 40, height: 40, color: scheme.surfaceContainerHighest, child: const Icon(Icons.extension_outlined, size: 20))
                : Image.network(webHtmlElementStrategy: rasqWebImageStrategy, g.iconUrl.toString(), width: 40, height: 40, fit: BoxFit.cover, errorBuilder: (_, _, _) => Container(width: 40, height: 40, color: scheme.surfaceContainerHighest)),
          ),
          title: g.name,
          subtitle: g.rating == null ? g.summary : '${'★' * g.rating!.clamp(0, 5)} ${g.reviewTitle.isEmpty ? g.reviewBody : g.reviewTitle}',
          onTap: () => context.push('/store/plugin/${Uri.encodeComponent(g.id)}'),
        );
    final items = reviews ? profile.reviewed : profile.published;
    if (items.isEmpty) return _message(context, reviews ? context.l10n.profilePageNoReviewsYet : context.l10n.profilePageNoPluginsPublished);
    return ListView(padding: const EdgeInsets.only(bottom: 96), children: [
      for (final g in items) tile(g),
    ]);
  }
}
