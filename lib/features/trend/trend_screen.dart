import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import '../home/create_fow.dart' show RadialCreateFab;
import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../l10n/l10n.dart';
import '../../shell/third_column.dart' show paneBack;
import '../home/post_row.dart';
import '../home/timeline_providers.dart';
import '../search/search_recent_users.dart' show SearchActionScope, recentSearchUsersProvider;
import '../search/search_filter.dart';
import '../search/search_filter_bar_view.dart';
import '../search/search_history.dart' show searchChipsProvider;
import '../users/user_list.dart';
import 'tendency_fows.dart';
import '../../shell/header_account_button.dart';
import '../../shell/scroll_memory.dart';
import 'trend_analysis.dart';
import 'trend_providers.dart';
import '../child_safe/child_safe_providers.dart' show childGateProvider;
import '../child_safe/child_safe_screens.dart' show ChildSafeBlockedView;
import '../ads/timeline_ads.dart';
import '../nodeprog/tl_components.dart' show TlConfig, TlDisplayMode, defaultTlConfig;
import '../nodeprog/tl_config_store.dart' show tlViewConfigProvider;
import '../nodeprog/tl_sections_view.dart';
import '../theme/tag_themes/atmos.dart';
import '../theme/tag_themes/tag_themes.dart';
import '../theme/theme_display.dart';
import '../settings/blocked_words.dart' show blockedWordMatcherProvider;
import '../../shell/window_controls.dart';

/// トレンドTL(検索結果): ∨ノート / フォロー中 / ユーザー.
/// ノート = 「フォロー中の反応」 + 「トレンド」(タグTL)。
///
/// 並び替え/絞り込みは検索フィルタ行(D-021): 検索バーの ∨ でトグル、設定後は
/// 常時表示。関連順は SearchRanker(ルールベース実働 + GLiNER/SigLIP は
/// ml.infer 配線後に有効, D-022)。選択中タブの再タップでも並び替えメニュー。
class TrendScreen extends ConsumerStatefulWidget {
  const TrendScreen({super.key, required this.tag, this.account});
  final String tag;

  /// このアカウント(`AccountId.key`)で開く (D-397): トレンドを出したアカウント / 「別のアカウントで開く」で選んだもの。
  /// null = 現在のアカウント(アカウントを切り替えるとついてくる)。ヘッダーのアカウントのボタン (D-411 → D-415) で選び直せる。
  final String? account;
  @override
  ConsumerState<TrendScreen> createState() => _TrendScreenState();
}

class _TrendScreenState extends ConsumerState<TrendScreen> {
  /// 位置を覚える (D-504): 第3カラムから第2カラムへ移って作り直されても、同じトレンド(タグ・アカウント)なら前の位置から。
  late final RememberedScrollController _scroll;
  late final _searchController = TextEditingController(text: widget.tag);

  /// この画面で読んでいるアカウント (D-397 の `account:`)。ヘッダーのアカウントのボタン (D-411 → D-415) で選び直すと、タグの TL・分析・
  /// フォロー中・ユーザーをそのアカウントのセッションで読み直す(どれもアカウントごとのプロバイダなので、キーが変わるだけ)。
  late String? _account = widget.account;
  TimelineKind get _kind => DynamicTimelines.tag(widget.tag);
  TrendQuery get _q => (tag: widget.tag, account: _account);
  AsyncNotifierProvider<TimelineNotifier, TimelineState> get _tl => timelineFor(_kind, account: _account);

  @override
  void didUpdateWidget(TrendScreen old) {
    super.didUpdateWidget(old);
    if (old.account != widget.account || old.tag != widget.tag) _account = widget.account;
  }

  /// ヘッダーのボタンでアカウントを選んだ。いまのアカウントを選んだら指定を外す(アカウントの切り替えについてくる、D-397 と同じ)。
  void _switchAccount(AccountId account) {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() => _account = account == ref.read(currentAccountProvider) ? null : account.key);
  }

  @override
  void initState() {
    super.initState();
    _scroll = RememberedScrollController(memory: ref.read(scrollMemoryProvider), id: () => scrollMemoryKey(ref, 'trend.${_account ?? ''}.${widget.tag}'));
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 600) ref.read(_tl.notifier).loadMore();
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 見守り (セキュリティ確認 2026-10-09 の [15]): どの入口(ルーター / 第3カラム / ほか)から開いても、検索を止めていれば
    // タグの検索を取りに行かない(ルーターと同じ関所)。
    if (ref.watch(childGateProvider).routeBlockReason('/trend') case final blocked?) {
      return Scaffold(body: SafeArea(child: ChildSafeBlockedView(key: const ValueKey('trend.childBlocked'), message: blocked)));
    }
    final session = ref.watch(sessionForAccountProvider(_account));
    final actions = session?.actions ?? const [];
    final tl = ref.watch(_tl);
    // ノードグラフ実配線 (D-113): trend.following / trend.users スコープ。
    final following = ref.watch(trendFollowingPostsProvider(_q));
    final rankedUsers = ref.watch(trendUsersProvider(_q));
    // その言葉で探した人 (D-602): トレンドの人の後ろに(重複は外す)。RASQ アカウントは印を付けて一番後ろ。
    final foundUsers = ref.watch(trendFoundUsersProvider(_q)).value;
    final notifier = ref.read(_tl.notifier);
    final manager = ref.watch(overlayManagerProvider);
    final filter = ref.watch(searchFilterProvider);
    final trends = ref.watch(trendingTagsProvider);
    // ジャンルのチップ = 同時検索の履歴 (D-600、検索ホームと同じ並び)。この画面の言葉は出さない。
    ref.watch(searchChipsProvider);
    final trendWords = [for (final t in trends.value ?? const <TrendTag>[]) t.tag].take(maxGenreChips).toList();
    final genreCandidates = [
      for (final t in ref.read(searchChipsProvider.notifier).chipsFor(trendWords))
        if (t != widget.tag) t,
    ];
    final opened = _account == null ? null : ref.watch(sessionsProvider).value?.allSessions.where((x) => x.account.key == _account).firstOrNull?.account;
    // 選ぶ一覧の印: このトレンドを出したアカウント (D-388)。
    final sources = ref.watch(sourcedTrendsProvider).value?.sources[trendKey(widget.tag)] ?? const <AccountId>[];
    final l10n = context.l10n;
    final community = ref.watch(communityTagThemeProvider(widget.tag));
    final tabs = [RasqTabItem(l10n.trendTabNotes), RasqTabItem(l10n.trendTabFollowing), RasqTabItem(l10n.trendTabUsers)];

    // チャイルドセーフ (D-307): 検索結果も TL と同じ絞り込み。
    final gate = ref.watch(childGateProvider);
    // ブロックしたワード (D-615) も検索の結果から外す。
    final words = ref.watch(blockedWordMatcherProvider);
    List<Post> apply(List<Post> posts) => words.filter(gate.filterPosts(applySearchFilter(posts, filter, query: widget.tag)));

    // 並び (D-442)。前の版の構成(セクションを並びに持てなかった)には、既定の「フォロー中の反応」を前に足す。
    final saved = ref.watch(tlViewConfigProvider('trend'));
    final def = defaultTlConfig('trend');
    final view = saved == null ? def : saved.layout < TlConfig.sectionsLayout ? saved.copyWith(sources: [...def.sources.where((s) => s.isSection), ...saved.sources]) : saved;
    final layout = tlPageLayout(view);

    // 投稿の間の広告 (D-438)。
    Widget rows(List<Post> posts) => Column(
          children: withTimelineAds(ref, posts, scope: 'trend', [
            for (final p in posts) Column(mainAxisSize: MainAxisSize.min, children: [PostRow(post: p, actions: actions, onAction: (a, {args = const {}}) => notifier.perform(p, a, args: args), onTap: () => context.pushPost(p)), const Divider()]),
          ]),
        );

    // コミュハッシュタグのテーマ (D-583 / D-587): このタグのページ全体に、着せ替えと同じ層で(設定の出す範囲・優先・ミュートを見る。
    // タグのページには作者がいないので、「フォローしている人だけ」でも出す)。
    final pageTheme = community != null && watchThemeVisible(ref, origin: ThemeOrigin.community, spec: community.spec) ? community.spec : null;
    return ThemedSurface(
      spec: pageTheme,
      followBrightness: ref.watch(themeFollowBrightnessProvider),
      // 検索のタイムライン (D-608): ここでアクションした人を、検索欄の「最近の人」に入れる。
      child: SearchActionScope(
      onAction: (user, via) => ref.read(recentSearchUsersProvider.notifier).record(user, via: via),
      child: DefaultTabController(
      length: tabs.length,
      child: Scaffold(
        // ＋ (D-381): ホームと同じ動き。投稿はこのワードのハッシュタグを入れて開く。
        floatingActionButton: RadialCreateFab(scope: 'trend', heroTag: 'fab.trend', postText: '#${widget.tag.replaceFirst(RegExp(r'^#'), '')} '),
        body: SafeArea(
          bottom: false,
          child: Column(children: [
          // ← でトレンドホームへ戻る。入力欄は編集可能で、そのまま次の検索を
          // 続けられる(submit で結果画面を置き換え)。フィルタは一体型タイル内。
          Padding(
            padding: const EdgeInsets.fromLTRB(RasqSpacing.xs, RasqSpacing.sm, RasqSpacing.sm, RasqSpacing.xs),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // 第3カラムに開いているとき (D-320) は、ほかのページの < と同じくカラムの中で戻る(前が無ければ閉じる)。
              // iPad の窓の 🚥 に重なるときは右へ (D-965)。
              AvoidWindowControls(
                child: RasqIconButton(
                  key: const ValueKey('trend.back'),
                  icon: Icons.arrow_back_ios_new,
                  size: 18,
                  tooltip: l10n.trendBackToHome,
                  onPressed: () {
                    if (!paneBack(context)) Navigator.of(context).maybePop();
                  },
                ),
              ),
              // どのアカウントで読んでいるか (D-415、D-411 の左下に浮かべたタイルをヘッダーへ移した): 丸いアイコン。
              // タップでその場にアカウントの選択(RASQ アカウント + その SNS アカウント、トレンドに出したアカウントに印)。
              Transform.translate(
                offset: const Offset(0, (RasqSizes.searchBarHeight - RasqSizes.minTap) / 2),
                child: HeaderAccountButton(key: const ValueKey('trend.accountButton'), id: 'trend.account', account: opened, marked: sources, markLabel: l10n.trendSourceAccountMark, onPick: _switchAccount),
              ),
              const SizedBox(width: RasqSpacing.xs),
              Expanded(
                child: SearchFilterBox(
                  controller: _searchController,
                  genreCandidates: genreCandidates,
                  showMediaSearch: true,
                  onSubmitted: (q) {
                    final tag = q.trim().replaceFirst(RegExp(r'^#'), '');
                    if (tag.isNotEmpty) ref.read(searchChipsProvider.notifier).record(tag, trendWords);
                    if (tag.isNotEmpty && tag != widget.tag) context.replaceTrend(tag, account: _account);
                  },
                ),
              ),
            ]),
          ),
          // コミュハッシュタグのテーマ (D-583、既定は無効): このタグのページだけ。
          if (community != null) TagThemeBanner(entry: community, caption: l10n.communityTagPageCaption, followBrightness: ref.watch(themeFollowBrightnessProvider)),
          Row(children: [
            Expanded(
              child: RasqTabs(
                items: tabs,
                onSelectedTabTap: (i, rect) async {
                  final s = await showSearchSortMenu(manager, rect, filter.sort);
                  if (s != null) ref.read(searchFilterProvider.notifier).set(filter.copyWith(sort: s));
                },
              ),
            ),
            // トレンドもタイムラインと同じ (D-090/D-103): RAi は TL のタブ行では隠し、設定だけ置く。
            // 傾向 FOW(指向性 / 刺激性、D-153)と、歯車 = トレンド TL のカスタマイズ (D-124 → D-431、TL と同じ画面)。
            RasqIconButton(key: const ValueKey('trend.tendency'), icon: Icons.tune, size: 20, tooltip: l10n.trendSettingsTooltip, onPressed: () => showTrendProfileSheet(context, ref)),
            RasqIconButton(key: const ValueKey('trend.customize'), icon: Icons.settings, size: 20, tooltip: l10n.trendCustomizeTooltip, onPressed: () => context.push(Routes.tlConfig('trend'))),
          ]),
          Expanded(
            child: TabBarView(children: [
              RefreshIndicator(
                onRefresh: () async {
                  ref.read(tlSectionsRefreshProvider.notifier).bump(); // 包んだ枠も (D-439)
                  ref.invalidate(trendAnalysisProvider(_q));
                  ref.invalidate(trendFollowingPostsProvider(_q));
                  ref.invalidate(trendFollowingActivityProvider(widget.tag));
                  ref.invalidate(trendUsersProvider(_q));
                  ref.invalidate(trendFoundUsersProvider(_q));
                  await notifier.refresh();
                },
                child: RasqSlideBar(controller: _scroll, child: ListView(controller: _scroll, physics: const AlwaysScrollableScrollPhysics(), children: [
                  // 並び (D-442): トレンド TL のカスタマイズの「SNSタイムライン」の順。既定は「フォロー中の反応」のセクション
                  // (AsTell / 会話のまとまり / 投稿 3 件)→ 本体(このページの検索結果)。
                  TlBlocks(key: const ValueKey('trend.blocks.before'), nodes: layout.before, query: widget.tag),
                  if (layout.main) RasqSectionHeader(title: l10n.trendTitle, topMargin: 0),
                  if (layout.main)
                    tl.when(
                    loading: () => const RasqLoading(),
                    error: (e, _) => RasqErrorView(code: e is SnsApiException ? e.code : ErrorCode.internalServerError.copyWith(message: '$e'), onRetry: notifier.refresh, retryLabel: l10n.trendReload),
                    data: (s) {
                      final posts = apply(s.posts);
                      // 表示モード (D-439): トレンド TL のカスタマイズで関連 TL / ユーザーを選んでいれば、その形で。
                      final display = view.display;
                      return posts.isEmpty
                          ? RasqEmptyView(title: l10n.trendEmptyTitle, hint: l10n.trendEmptyHint)
                          : display != TlDisplayMode.timeline
                              ? TlPostsDisplay(key: ValueKey('trend.display.${display.name}'), posts: posts, mode: display, scrollable: false, kind: _kind)
                              : Column(children: [rows(posts), if (s.loadingMore) const RasqLoading()]);
                    },
                  ),
                  TlBlocks(key: const ValueKey('trend.blocks.after'), nodes: layout.after, query: widget.tag),
                ])),
              ),
              following.when(
                loading: () => const RasqLoading(),
                error: (e, _) => RasqErrorView(code: e is SnsApiException ? e.code : ErrorCode.internalServerError.copyWith(message: '$e')),
                data: (fp) {
                  final posts = apply(fp);
                  return posts.isEmpty
                      ? RasqEmptyView(title: l10n.trendFollowingEmptyTitle, hint: l10n.trendFollowingEmptyHint)
                      : ListView(children: [rows(posts)]);
                },
              ),
              if (!gate.searchAllowed('users'))
                ChildSafeBlockedView(message: l10n.trendUsersBlocked)
              else
              rankedUsers.when(
                loading: () => const RasqLoading(),
                error: (e, _) => RasqErrorView(code: e is SnsApiException ? e.code : ErrorCode.internalServerError.copyWith(message: '$e')),
                data: (users) {
                  // ユーザーはリアクション合計順(古い順のみ昇順に反転)。
                  final ranked = [...users]..sort((x, y) => filter.sort == SearchSort.oldest ? x.$2.compareTo(y.$2) : y.$2.compareTo(x.$2));
                  // 探した人 (D-602) はトレンドの人の後ろ(同じ人は 1 つ)。
                  final seen = {for (final e in ranked) e.$1.summary.key};
                  final found = [for (final u in foundUsers?.sns ?? const <UserSummary>[]) if (seen.add(u.key)) u];
                  final rasq = foundUsers?.rasq ?? const [];
                  if (ranked.isEmpty && found.isEmpty && rasq.isEmpty) return RasqEmptyView(title: l10n.trendUsersEmpty);
                  // このページを開いたアカウント (D-397) の一覧として(フォロー状態はそのアカウントから)。
                  // 行のタップも、このアカウントでプロフィールを開く(UserList が `pushUser(user, account:)` へ渡す、D-469 / D-472)。
                  final list = UserList(users: [for (final e in ranked) e.$1.summary, ...found], subtitles: {for (final e in ranked) e.$1.summary.id: l10n.trendUserReactions(e.$2)}, account: _account, shrinkWrap: rasq.isNotEmpty);
                  if (rasq.isEmpty) return list;
                  return ListView(key: const ValueKey('trend.users.withRasq'), children: [
                    list,
                    const Divider(),
                    for (final a in rasq)
                      ListTile(
                        key: ValueKey('trend.users.rasq.${a.handle}'),
                        leading: RasqAvatar(imageUrl: a.avatarUrl, size: RasqSizes.avatarSm, fallbackLabel: a.label),
                        title: Text(a.label, maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text('@${a.handle}', maxLines: 1, overflow: TextOverflow.ellipsis),
                        // RASQ アカウントの印 (§5 Q8)。
                        trailing: const RasqPill(label: 'RASQ', outlined: true),
                        onTap: () => context.pushRasqAccount(a.handle),
                      ),
                  ]);
                },
              ),
            ]),
          ),
        ]),
        ),
      ),
    ),
    ),
    );
  }
}
