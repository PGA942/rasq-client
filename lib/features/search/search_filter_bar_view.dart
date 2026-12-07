import 'dart:async';

import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import 'search_filter.dart';
import 'search_history.dart' show searchHistoryProvider;
import 'media_search.dart';
import 'search_cdn.dart';
import 'search_recent_users.dart';
import '../../l10n/l10n.dart';
import '../../shell/third_column.dart' show fowColumnOf;
import '../trend/tendency_fows.dart' show openTendencyFow;

/// 検索ボックス(一体型展開タイル, D-021 改)の配線。
///
/// 展開条件: 入力欄フォーカス中 / 先頭 ∨ トグル。絞り込み中(`filter.dirty`)に外を押した / フォーカスが外れたら畳み、
/// **有効な項目だけ**(並び替え・期間・選んだジャンル)を入力欄の中に右詰めの小さいチップで出す。押すとまた開く (D-601)。
/// 展開部はソート・期間チップ + 入れ子のスタジアム形ジャンルボタン + ⚙。
/// 検索ホーム(avatar 横)とトレンドTL(← 横、編集可で検索を続けられる)で共用。
class SearchFilterBox extends ConsumerStatefulWidget {
  const SearchFilterBox({super.key, this.controller, this.focusNode, this.hintText, this.onSubmitted, this.genreCandidates = const [], this.showRecentUsers = false, this.filterProvider, this.sortOptions = SearchSort.values, this.showSettings = true, this.showMediaSearch = false});

  final TextEditingController? controller;
  final FocusNode? focusNode;

  /// null = 「検索」。
  final String? hintText;
  final ValueChanged<String>? onSubmitted;

  /// 履歴 / トレンドの言葉 (D-600)。開いた欄に 1 行ずつ並べる (D-608)。
  final List<String> genreCandidates;

  /// 開いた欄に「最近の人」(検索のタイムラインからアクションした人、D-608) を出すか。検索ホームだけ(検索のタイムラインでは出さない)。
  final bool showRecentUsers;

  /// 絞り込みの状態。null = 検索の [searchFilterProvider](検索ホーム → トレンド TL で共有)。DM の検索は自分の状態 (D-610)。
  final NotifierProvider<SearchFilterStore, SearchFilterState>? filterProvider;

  /// 並び替えの選択肢(DM は「リアクションの多い順」が無い、D-610)。
  final List<SearchSort> sortOptions;

  /// 「検索の設定 ∨」(D-608) を出すか(DM の検索では出さない)。
  final bool showSettings;

  /// メディアで探す (D-620): CDN にメディアの口があれば、入力欄の右に +。添付すると欄が広がり、添付で探す。
  final bool showMediaSearch;

  @override
  ConsumerState<SearchFilterBox> createState() => _SearchFilterBoxState();
}

class _SearchFilterBoxState extends ConsumerState<SearchFilterBox> {
  bool _toggled = false;
  FocusNode? _ownedFocus;

  /// 並び替え / 期間のドロップダウンを開いている間(そこを押すのは「外」ではない)。
  bool _menuOpen = false;

  /// スワイプで消した言葉 (D-623)。履歴の保存を待たずに、その場で行を外す(消した Dismissible を木に残さない)。
  final Set<String> _swiped = {};

  NotifierProvider<SearchFilterStore, SearchFilterState> get _filterProvider => widget.filterProvider ?? searchFilterProvider;

  FocusNode get _focus => widget.focusNode ?? (_ownedFocus ??= FocusNode());

  /// 入力欄の字(× と、言葉を押したときに未入力かを見る、D-608)。渡されなければ自分で持つ。
  TextEditingController? _ownedController;
  TextEditingController get _controller => widget.controller ?? (_ownedController ??= TextEditingController());

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
  }

  void _onFocus() => setState(() {
    // 絞り込み中にフォーカスが外れたら畳む (D-601)。
    if (!_focus.hasFocus && !_menuOpen && ref.read(_filterProvider).dirty) _toggled = false;
  });

  /// 欄の外を押した (D-601): 絞り込み中なら畳む(有効な項目だけが欄の中に残る)。
  void _onTapOutside(PointerDownEvent _) {
    if (_menuOpen || !ref.read(_filterProvider).dirty || !(_toggled || _focus.hasFocus)) return;
    setState(() => _toggled = false);
    _focus.unfocus();
  }

  Future<T?> _withMenu<T>(Future<T?> Function() open) async {
    // 閉じたあとも開いたまま(設定を変えて、そのまま探せるように)。
    setState(() {
      _menuOpen = true;
      _toggled = true;
    });
    try {
      return await open();
    } finally {
      if (mounted) setState(() => _menuOpen = false);
    }
  }

  /// 欄を閉じる(言葉で探した / 人を開いた)。
  void _collapse() {
    setState(() => _toggled = false);
    _focus.unfocus();
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    _ownedFocus?.dispose();
    _ownedController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(_filterProvider);
    final manager = ref.watch(overlayManagerProvider);
    void update(SearchFilterState next) => ref.read(_filterProvider.notifier).set(next);

    // メディアで探す (D-620)。添付があれば欄は開いたまま。
    final mediaTypes = widget.showMediaSearch ? ref.watch(searchMediaTypesProvider) : const <SearchMediaType>[];
    final attachment = widget.showMediaSearch ? ref.watch(searchAttachmentProvider) : null;
    void submit(String q) {
      if (attachment != null) return openMediaSearch(context, attachment, q);
      widget.onSubmitted?.call(q);
    }

    // 検索の設定 / 並び / 期間のメニューを開いている間は畳まない (D-623。フォーカスが外れて欄ごと ⚙ が消えていた)。
    final expanded = _toggled || _focus.hasFocus || _menuOpen || attachment != null;
    final summary = !expanded && filter.dirty;
    final plus = mediaTypes.isEmpty
        ? null
        : RasqIconButton(key: const ValueKey('search.media.add'), icon: Icons.add_circle_outline, size: 20, tooltip: context.l10n.searchMediaAdd, onPressed: () => pickSearchMedia(ref));
    // 欄の中(チップ・∨・歯車)を押すのは「外」ではない(入力欄のフォーカスも外さない)。
    return TextFieldTapRegion(
      onTapOutside: _onTapOutside,
      child: LayoutBuilder(
        builder: (context, box) => RasqExpandableSearchBox(
          key: const ValueKey('search.filter'),
          expanded: expanded,
          controller: _controller,
          focusNode: _focus,
          hintText: widget.hintText ?? context.l10n.searchHint,
          onSubmitted: submit,
          onDropdownTap: () => setState(() => _toggled = !_toggled),
          // 畳んだ絞り込み中 (D-601): 有効な項目だけを右詰めの小さいチップで。押すと開く。メディアの口があれば右端に + (D-620)。
          barTrailing: summary || plus != null
              ? Row(mainAxisSize: MainAxisSize.min, children: [
                  if (summary) Flexible(child: _ActiveFilterSummary(filter: filter, maxWidth: box.maxWidth.isFinite ? box.maxWidth * 0.55 : 200, onTap: () => setState(() => _toggled = true))),
                  ?plus,
                ])
              : null,
          barBelow: attachment == null ? null : SearchAttachmentRow(attachment: attachment, onSearch: () => submit(_controller.text)),
          filterChips: buildSortPeriodChips(
            filter: filter,
            onSortTap: (rect) async {
              final s = await _withMenu(() => showSearchSortMenu(manager, rect, filter.sort, options: widget.sortOptions));
              if (s != null) update(ref.read(_filterProvider).copyWith(sort: s));
            },
            onPeriodTap: (rect) async {
              final p = await _withMenu(() => showSearchPeriodMenu(manager, rect, filter.period));
              if (p != null) update(ref.read(_filterProvider).copyWith(period: p));
            },
          ),
          // ジャンルのチップは、1 行ずつの言葉の並びへ (D-608)。
          onReset: filter.dirty ? () => update(SearchFilterState.initial) : null,
          onClear: _controller.clear,
          // 検索の設定 (D-608): 前の ⚙ の下からのシートは、このボタンの下に付く FOW に。
          trailing: !widget.showSettings
              ? null
              : Builder(
                  builder: (bctx) => InkWell(
                    key: const ValueKey('search.settings'),
                    borderRadius: BorderRadius.circular(RasqSizes.radiusSm),
                    onTap: () {
                      final box = bctx.findRenderObject() as RenderBox;
                      _withMenu(() => showSearchSettingsFow(ref, box.localToGlobal(Offset.zero) & box.size, column: fowColumnOf(context), context: context));
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.xs, vertical: 6),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(context.l10n.searchSettings, style: RasqTypography.count),
                          const Icon(Icons.keyboard_arrow_down, size: 16),
                        ],
                      ),
                    ),
                  ),
                ),
          // 背の低い画面(横向きなど)でもはみ出さないよう、画面の 45% まで。それ以上は欄の中で送る。
          below: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.45),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.showRecentUsers) RecentSearchUsersRow(onOpen: _collapse),
                  _SearchWords(
                    filter: filter,
                    candidates: [for (final g in widget.genreCandidates) if (!_swiped.contains(g)) g],
                    history: {for (final e in ref.watch(searchHistoryProvider)) e.query.toLowerCase()},
                    // 未入力なら、押した言葉でそのまま探す。入力中なら、その言葉で絞り込む(ジャンル)。
                    onTap: (w) {
                      final text = _controller.text.trim();
                      if (text.isEmpty && !filter.genres.contains(w)) {
                        _collapse();
                        submit(w);
                      } else {
                        update(ref.read(_filterProvider).toggleGenre(w));
                      }
                    },
                    // 履歴の言葉は横にスワイプで消す (D-623)。絞り込みに使っていれば、それも外す。
                    onRemove: (w) {
                      setState(() => _swiped.add(w));
                      final key = w.toLowerCase();
                      final notifier = ref.read(searchHistoryProvider.notifier);
                      for (final e in ref.read(searchHistoryProvider)) {
                        if (e.query.toLowerCase() == key) notifier.remove(e.query);
                      }
                      final f = ref.read(_filterProvider);
                      if (f.genres.contains(w)) update(f.toggleGenre(w));
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 畳んだ絞り込み中の、有効な項目のチップ (D-601): 並び替え(関連順以外)・期間(すべて以外)・選んだジャンル。入力欄の右端に右詰め。
class _ActiveFilterSummary extends StatelessWidget {
  const _ActiveFilterSummary({required this.filter, required this.maxWidth, required this.onTap});
  final SearchFilterState filter;
  final double maxWidth;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final labels = [if (filter.sort != SearchSort.relevance) filter.sort.label, if (filter.period != SearchPeriod.all) filter.period.label, for (final g in filter.genres) '#$g'];
    return Semantics(
      button: true,
      label: context.l10n.searchFilterSummarySemantics,
      child: InkWell(
        key: const ValueKey('search.filter.summary'),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            reverse: true,
            child: Padding(
              padding: const EdgeInsets.only(left: 4, right: RasqSpacing.sm),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (i, t) in labels.indexed)
                    Container(
                      key: ValueKey('search.filter.summary.$i'),
                      margin: const EdgeInsets.only(left: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                      decoration: ShapeDecoration(
                        color: scheme.primaryContainer,
                        shape: StadiumBorder(side: BorderSide(color: scheme.primary, width: 0.8)),
                      ),
                      child: Text(t, style: TextStyle(fontSize: 10, height: 1.3, color: scheme.onPrimaryContainer)),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 検索欄の言葉の並び (D-608): 履歴 / トレンド (D-600 のジャンルのチップ) を 1 行ずつ。左に印(最近の検索 / トレンド)、
/// 絞り込みに使っている言葉は右にチェック。
class _SearchWords extends StatelessWidget {
  const _SearchWords({required this.filter, required this.candidates, required this.history, required this.onTap, required this.onRemove});
  final SearchFilterState filter;
  final List<String> candidates;
  final Set<String> history;

  /// 履歴の言葉を消す(横にスワイプ、D-623)。トレンドの言葉は消せない。
  final ValueChanged<String> onRemove;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final words = <String>[
      ...filter.genres,
      for (final g in candidates)
        if (!filter.genres.contains(g)) g,
    ].take(maxGenreChips).toList();
    if (words.isEmpty) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final w in words) _swipeToRemove(context, w, InkWell(
            key: ValueKey('search.word.$w'),
            onTap: () => onTap(w),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 40),
              child: Row(
                children: [
                  Icon(
                    history.contains(w.toLowerCase()) ? Icons.history : Icons.trending_up,
                    size: 18,
                    color: scheme.onSurfaceVariant,
                    semanticLabel: history.contains(w.toLowerCase()) ? context.l10n.searchWordHistory : context.l10n.searchWordTrend,
                  ),
                  const SizedBox(width: RasqSpacing.sm),
                  Expanded(
                    child: Text(w, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodyMedium),
                  ),
                  if (filter.genres.contains(w)) Icon(Icons.check, size: 18, color: scheme.primary),
                ],
              ),
            ),
          )),
      ],
    );
  }

  /// 履歴の言葉だけ、左右どちらへのスワイプでも消せる。下地は赤(消す操作の色)。
  Widget _swipeToRemove(BuildContext context, String w, Widget row) {
    if (!history.contains(w.toLowerCase())) return row;
    final scheme = Theme.of(context).colorScheme;
    Widget bg(Alignment a) => Container(
          color: scheme.errorContainer,
          alignment: a,
          padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.md),
          child: Icon(Icons.delete_outline, size: 20, color: scheme.onErrorContainer),
        );
    return Dismissible(
      key: ValueKey('search.word.dismiss.$w'),
      background: bg(Alignment.centerLeft),
      secondaryBackground: bg(Alignment.centerRight),
      onDismissed: (_) => onRemove(w),
      child: Semantics(
        customSemanticsActions: {CustomSemanticsAction(label: context.l10n.searchWordRemove(w)): () => onRemove(w)},
        child: row,
      ),
    );
  }
}

/// 検索の設定 FOW (D-608): 「検索の設定 ∨」の下に付けて出す。前の ⚙ の下からのシートの中身(傾向・トレンドのプラグイン(D-866 で画面へ)・
/// キャッシュと通信・最近の検索を消す)に、最近の人を消すを足した。外を押すか、キャンセルで閉じる。
const searchSettingsFowId = 'search.settings';

/// [context] = 検索欄の context(指向性 / 刺激性のシートの保存の知らせに使う。FOW の中の context は閉じると消える)。
Future<void> showSearchSettingsFow(WidgetRef ref, Rect anchor, {int column = 0, BuildContext? context}) {
  final manager = ref.read(overlayManagerProvider);
  final l10n = appL10n;
  return manager.showFow<void>(
    id: searchSettingsFowId,
    spec: FowSpec(
      type: FowPanelType.widget,
      title: l10n.searchSettings,
      cancelText: l10n.searchSettingsCancel,
      closeOnOutsideTap: true,
      anchor: anchor,
      anchorBelow: true,
      // 検索欄のあるカラムに出す (D-623。前は 1 列目に出ていた)。
      columnIndex: column,
      initialHeightFactor: 0.45,
      minHeightFactor: 0.3,
      maxHeightFactor: 0.8,
    ),
    semanticsLabel: l10n.searchSettings,
    // 段が低くても全部組む(ListView だと見えていない行が無いことになる)。
    builder: (ctx, handle) => SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 前は「準備中」だった 2 行 (D-866): 指向性 / 刺激性 = トレンドと同じ指向性 / 刺激性のシート(設定の「トレンドの
          // 指向性/刺激性」と同じもの、D-470)、トレンドのプラグイン = 設定の DSL の画面。
          RasqWarningListTile(
            key: const ValueKey('search.settings.tendency'),
            title: ctx.l10n.searchSettingsTendency,
            onTap: () {
              final at = context != null && context.mounted ? context : ctx;
              handle.close();
              unawaited(openTendencyFow(at, ref));
            },
          ),
          RasqListTile(
            key: const ValueKey('search.settings.trendPlugins'),
            title: ctx.l10n.searchSettingsTrendPlugins,
            onTap: () {
              handle.close();
              ref.read(routerProvider).push('${Routes.settings}/dsl/plugins.trend');
            },
          ),
          // キャッシュネットワーク (D-620): 設定の CDN の画面へ。
            RasqListTile(
              key: const ValueKey('search.settings.cdn'),
              title: ctx.l10n.searchSettingsCacheNetwork,
              onTap: () {
                handle.close();
                ref.read(routerProvider).push(Routes.settingsSearchCdn);
              },
            ),
          // 最近の検索を消す。ジャンルのチップ(同時検索の履歴、D-600)もトレンドに戻る。
          // 消す 2 つは > を付けず、赤い文字 (D-623。ほかの画面へは移らない操作)。
          RasqListTile(
            key: const ValueKey('search.settings.clearHistory'),
            title: ctx.l10n.searchSettingsClearHistory,
            chevron: false,
            titleColor: Theme.of(ctx).colorScheme.error,
            onTap: () {
              ref.read(searchHistoryProvider.notifier).clear();
              handle.close();
            },
          ),
          RasqListTile(
            key: const ValueKey('search.settings.clearUsers'),
            title: ctx.l10n.searchSettingsClearUsers,
            chevron: false,
            titleColor: Theme.of(ctx).colorScheme.error,
            divider: false,
            onTap: () {
              ref.read(recentSearchUsersProvider.notifier).clear();
              handle.close();
            },
          ),
        ],
      ),
    ),
  );
}
