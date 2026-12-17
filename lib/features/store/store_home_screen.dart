import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rasq_design/rasq_design.dart';

import '../../app/router.dart';
import '../../backend/announcements_api.dart' show RasqAnnouncement;
import '../../backend/orgate_client.dart' show centralClientProvider;
import '../../l10n/l10n.dart';
import '../../shell/headers.dart';
import '../../shell/page_panes.dart';
import 'store_manage_screen.dart' show StoreManageScreen;
import '../settings/settings_dsl.dart';
import 'store_client.dart' show StoreHomeSections;
import 'store_featured.dart';
import 'store_models.dart';
import 'store_providers.dart';
import 'store_refresh.dart';
import 'store_tile.dart';

/// ストアホームの表示設定(KV `store.home.v1`)。`showInstalled` = インストール済みもタイルの列に出す(既定は出さない)。
const storeHomeArea = 'store.home';

/// インストール済みもホームに出すか (D-353)。
final storeHomeShowInstalledProvider = Provider<bool>((ref) => ref.watch(settingsAreaProvider(storeHomeArea)).value?['showInstalled'] == true);

/// 1 つの列に並べる数(ユーザー指定: 7 個くらい)。
const storeHomeRowLength = 7;

/// プラグインストアのホーム (M4 / D-120 → D-353): 検索欄(タップで検索画面へ)+ **今週のトレンド / 新着** の横の列
/// (AsTell のホームと同じ並べ方、1 列 7 個まで)。タイル = [StorePluginTile]。インストール済みは既定で出さない
/// (設定 = 右上の歯車 → プラグインを管理 →「インストール済みもホームに出す」)。掲載は審査済みのみ(D-004 ②)。
class StoreHomeScreen extends ConsumerStatefulWidget {
  const StoreHomeScreen({super.key});

  @override
  ConsumerState<StoreHomeScreen> createState() => _StoreHomeScreenState();
}

/// 非同期更新 (D-358): スワイプで読み直しても、並んでいるタイルは位置を変えない。開いてから新しく公開されたものだけを
/// 列の先頭に足す(「NEW」の札)。
class _StoreHomeScreenState extends ConsumerState<StoreHomeScreen> {
  List<StorePluginCard>? _trending;
  List<StorePluginCard>? _recent;
  final _known = <String>{};
  final _fresh = <String>{};

  StoreHomeSections? _seededFrom;

  /// 最初の読み込みで並べる。ほかの理由(アカウントの切り替えなど)で読み直されたら、同じく位置を保って足す(札は付けない)。
  void _seed(StoreHomeSections h) {
    if (identical(h, _seededFrom)) return;
    _seededFrom = h;
    if (_trending == null) {
      _trending = h.trending;
      _recent = h.recent;
    } else {
      final t = mergeFreshCards(_trending!, h.trending, _known);
      _trending = t.cards;
      _recent = mergeFreshCards(_recent!, h.recent, {..._known, ...t.added}).cards;
    }
    _known.addAll([for (final c in [...h.trending, ...h.recent, ...h.bookmarks]) c.id]);
  }

  Future<void> _refresh() async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final StoreHomeSections next;
    try {
      next = await ref.read(storeClientProvider).home();
    } catch (e) {
      messenger?.showSnackBar(SnackBar(content: Text(appL10n.storeReloadFailed('$e'))));
      return;
    }
    if (!mounted) return;
    ref.invalidate(storeHomeExtrasProvider);
    final t = mergeFreshCards(_trending ?? const [], next.trending, _known);
    // トレンドで足したものは新着の列には重ねて足さない(同じものが 2 回「NEW」にならないように)。
    final r = mergeFreshCards(_recent ?? const [], next.recent, {..._known, ...t.added});
    setState(() {
      _trending = t.cards;
      _recent = r.cards;
      _fresh.addAll({...t.added, ...r.added});
      _known.addAll({...t.added, ...r.added, for (final c in next.bookmarks) c.id});
    });
    final n = t.added.length + r.added.length;
    messenger?.showSnackBar(SnackBar(content: Text(n == 0 ? appL10n.storeNoNewPlugins : appL10n.storeNewPluginsAdded(n))));
  }

  @override
  Widget build(BuildContext context) {
    final home = ref.watch(storeHomeProvider);
    final installed = {for (final p in ref.watch(installedPluginsProvider)) p.id: p.version};
    final showInstalled = ref.watch(storeHomeShowInstalledProvider);

    // 足したもの(NEW)は 7 個の枠の外(ぶんだけ列が伸びる)。
    List<StorePluginCard> pick(List<StorePluginCard> cards) {
      final visible = [for (final c in cards) if (showInstalled || !installed.containsKey(c.id)) c];
      final fresh = visible.where((c) => _fresh.contains(c.id)).length;
      return visible.take(storeHomeRowLength + fresh).toList();
    }

    // おすすめ / ストーリー (D-945): 運営が選んだもの(Central の `GET /store/home`)。
    final extras = ref.watch(storeHomeExtrasProvider).value ?? const StoreHomeExtras();
    final tag = Localizations.localeOf(context).toLanguageTag();
    List<(StorePluginCard, String?)> featured(StoreHomeSections h) {
      final known = {for (final c in [...?_trending, ...?_recent, ...h.bookmarks]) c.id: c};
      return [
        for (final f in extras.featured)
          if (known[f.pluginId] ?? ref.watch(storePluginProvider(f.pluginId)).value case final c?)
            (c, f.blurb.isEmpty ? null : RasqAnnouncement.localized(f.blurb, tag)),
      ];
    }

    final stories = [
      ...extras.stories,
      if (extras.stories.isEmpty && RasqDeveloperMode.of(context)) sampleStoreStory(context.l10n, tag),
    ];

    Widget page({required bool wide}) => Scaffold(
      appBar: RasqPageHeader(
        title: context.l10n.storeHomeTitle,
        // … の代わりに歯車 (D-353)。
        showMore: false,
        actions: [
          // カスタムプラグイン (D-357): インストール済みのページ型を開く / 招待コードで参加。サイドバーから移した (2026-12-10)。
          RasqIconButton(key: const ValueKey('store.home.custom'), icon: Icons.dashboard_customize_outlined, tooltip: context.l10n.storeHomeCustomPlugins, onPressed: () => context.push(Routes.customPlugins)),
          // 2 カラムでは「プラグインを管理」は右のカラムに出ている。
          if (!wide) RasqIconButton(key: const ValueKey('store.home.manage'), icon: Icons.settings_outlined, tooltip: context.l10n.storeManageTitle, onPressed: () => context.push(Routes.storeManage)),
        ],
      ),
      body: Column(children: [
        // 検索欄は他の検索画面と同じ部品(RasqExpandableSearchBox)。ここでは押すと検索画面へ。
        Padding(
          padding: const EdgeInsets.fromLTRB(RasqSpacing.sm, RasqSpacing.sm, RasqSpacing.sm, RasqSpacing.xs),
          child: RasqExpandableSearchBox(
            key: const ValueKey('store.home.search'),
            expanded: false,
            readOnly: true,
            hintText: context.l10n.storeSearchTitle,
            onTap: () => context.push(Routes.storeSearch()),
          ),
        ),
        Expanded(
          child: home.when(
            loading: () => const RasqLoading(),
            error: (e, _) => RasqEmptyView(title: context.l10n.storeConnectFailed, hint: '$e'),
            data: (h) {
              _seed(h);
              final curated = featured(h);
              final trending = pick(_trending!);
              // 選ばれていないとき、開発者モードではトレンドの上の 5 つで見え方を確かめられる(ふだんは出さない)。
              final carousel = curated.isNotEmpty || !RasqDeveloperMode.of(context) ? curated : [for (final c in trending.take(5)) (c, null)];
              return RefreshIndicator(
                onRefresh: _refresh,
                child: ListView(physics: const AlwaysScrollableScrollPhysics(), children: [
                  // RASQ サーバーにつないでいない (D-393): アプリ同梱のプラグインだけを出していると伝える(作り物の掲載は出さない)。
                  if (ref.watch(centralClientProvider) == null)
                    RasqNotice(
                      key: const ValueKey('store.home.offline'),
                      margin: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, 0),
                      text: context.l10n.storeHomeOffline,
                      detail: context.l10n.storeHomeOfflineDetail,
                    ),
                  // おすすめ(横にスワイプ)→ その直下にストーリー (D-945)。
                  if (carousel.isNotEmpty) StoreFeaturedCarousel(key: const ValueKey('store.home.featured'), title: context.l10n.storeHomeRecommended, items: carousel, wide: wide),
                  if (stories.isNotEmpty) StoreStoryRow(key: const ValueKey('store.home.stories'), stories: stories),
                  if (trending.isNotEmpty) StoreTileRow(key: const ValueKey('store.home.trending'), title: context.l10n.storeHomeTrending, cards: trending, installed: installed, fresh: _fresh),
                  // 2 カラム (D-925): 「新着」は小さいタイル(画像なし・説明は省略)を並べる。
                  if (wide)
                    StoreCompactTileGrid(key: const ValueKey('store.home.recent'), title: context.l10n.storeHomeRecent, cards: pick(_recent!), installed: installed, fresh: _fresh)
                  else
                    StoreTileRow(key: const ValueKey('store.home.recent'), title: context.l10n.storeHomeRecent, cards: pick(_recent!), installed: installed, fresh: _fresh),
                  RasqNotice(
                    margin: const EdgeInsets.all(RasqSpacing.page),
                    text: context.l10n.storeHomeReviewedOnly,
                    detail: context.l10n.storeHomeReviewedOnlyDetail,
                  ),
                ]),
              );
            },
          ),
        ),
      ]),
    );

    // 2 カラム (D-925): 左 = ホーム(大型カラム)、右 = プラグインを管理(小型カラム)。
    return RasqPagePanes(
      leftLarge: true,
      narrow: page(wide: false),
      left: page(wide: true),
      right: const StoreManageScreen(inPane: true),
    );
  }
}

/// 小さいタイルを並べる (D-925: 2 カラムのストアのホームの「新着」)。幅に合わせて列の数を決める。
class StoreCompactTileGrid extends StatelessWidget {
  const StoreCompactTileGrid({super.key, required this.title, required this.cards, required this.installed, this.fresh = const {}});
  final String title;
  final List<StorePluginCard> cards;
  final Map<String, String> installed;
  final Set<String> fresh;

  /// 小さいタイルの高さ。
  static const tileHeight = 96.0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      RasqSectionHeader(title: title, topMargin: RasqSpacing.sm),
      if (cards.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page, vertical: RasqSpacing.sm),
          child: Text(context.l10n.storeRowEmpty, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
        )
      else
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page),
          child: LayoutBuilder(builder: (context, constraints) {
            const gap = RasqSpacing.sm;
            final columns = ((constraints.maxWidth + gap) / (260 + gap)).floor().clamp(1, 4);
            final w = (constraints.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(spacing: gap, runSpacing: gap, children: [
              for (final c in cards)
                StoreFreshMark(
                  key: ValueKey('store.slot.${c.id}'),
                  fresh: fresh.contains(c.id),
                  child: StorePluginTile(
                    card: c,
                    compact: true,
                    installedVersion: installed[c.id],
                    width: w,
                    height: tileHeight,
                    onTap: () => context.push(Routes.storePlugin(c.id)),
                  ),
                ),
            ]);
          }),
        ),
    ]);
  }
}

/// 見出し + タイルの横の列。空なら案内だけ。
class StoreTileRow extends StatelessWidget {
  const StoreTileRow({super.key, required this.title, required this.cards, required this.installed, this.fresh = const {}});
  final String title;
  final List<StorePluginCard> cards;

  /// 入っているプラグインの id → 版(タイルのボタン: 開く / 更新)。
  final Map<String, String> installed;

  /// 読み直しで新しく足したもの(「NEW」の札、D-358)。
  final Set<String> fresh;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // 狭い画面(スマホ)ではタイルを画面幅に合わせて縮める(横は少し先が見えるように)。
    final width = (MediaQuery.sizeOf(context).width - RasqSpacing.page * 2 - 24).clamp(260.0, storeTileWidth);
    final height = width * storeTileHeight / storeTileWidth;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      RasqSectionHeader(title: title, topMargin: RasqSpacing.sm),
      if (cards.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page, vertical: RasqSpacing.sm),
          child: Text(context.l10n.storeRowEmpty, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
        )
      else
        SizedBox(
          height: height,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page),
            itemCount: cards.length,
            separatorBuilder: (_, _) => const SizedBox(width: RasqSpacing.sm),
            itemBuilder: (context, i) => StoreFreshMark(
              key: ValueKey('store.slot.${cards[i].id}'),
              fresh: fresh.contains(cards[i].id),
              child: StorePluginTile(
                card: cards[i],
                installedVersion: installed[cards[i].id],
                width: width,
                height: height,
                onTap: () => context.push(Routes.storePlugin(cards[i].id)),
              ),
            ),
          ),
        ),
    ]);
  }
}
