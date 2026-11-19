import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

import '../../app/providers.dart';
import 'search_filter.dart';
import 'search_history.dart' show searchHistoryProvider;
import '../../l10n/l10n.dart';

/// 検索ボックス(一体型展開タイル, D-021 改)の配線。
///
/// 展開条件: 入力欄フォーカス中 / 先頭 ∨ トグル。絞り込み中(`filter.dirty`)に外を押した / フォーカスが外れたら畳み、
/// **有効な項目だけ**(並び替え・期間・選んだジャンル)を入力欄の中に右詰めの小さいチップで出す。押すとまた開く (D-601)。
/// 展開部はソート・期間チップ + 入れ子のスタジアム形ジャンルボタン + ⚙。
/// 検索ホーム(avatar 横)とトレンドTL(← 横、編集可で検索を続けられる)で共用。
class SearchFilterBox extends ConsumerStatefulWidget {
  const SearchFilterBox({
    super.key,
    this.controller,
    this.focusNode,
    this.hintText,
    this.onSubmitted,
    this.genreCandidates = const [],
  });

  final TextEditingController? controller;
  final FocusNode? focusNode;
  /// null = 「検索」。
  final String? hintText;
  final ValueChanged<String>? onSubmitted;
  final List<String> genreCandidates;

  @override
  ConsumerState<SearchFilterBox> createState() => _SearchFilterBoxState();
}

class _SearchFilterBoxState extends ConsumerState<SearchFilterBox> {
  bool _toggled = false;
  FocusNode? _ownedFocus;

  /// 並び替え / 期間のドロップダウンを開いている間(そこを押すのは「外」ではない)。
  bool _menuOpen = false;

  FocusNode get _focus => widget.focusNode ?? (_ownedFocus ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
  }

  void _onFocus() => setState(() {
        // 絞り込み中にフォーカスが外れたら畳む (D-601)。
        if (!_focus.hasFocus && !_menuOpen && ref.read(searchFilterProvider).dirty) _toggled = false;
      });

  /// 欄の外を押した (D-601): 絞り込み中なら畳む(有効な項目だけが欄の中に残る)。
  void _onTapOutside(PointerDownEvent _) {
    if (_menuOpen || !ref.read(searchFilterProvider).dirty || !(_toggled || _focus.hasFocus)) return;
    setState(() => _toggled = false);
    _focus.unfocus();
  }

  Future<T?> _withMenu<T>(Future<T?> Function() open) async {
    _menuOpen = true;
    try {
      return await open();
    } finally {
      _menuOpen = false;
    }
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    _ownedFocus?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(searchFilterProvider);
    final manager = ref.watch(overlayManagerProvider);
    void update(SearchFilterState next) => ref.read(searchFilterProvider.notifier).set(next);

    final expanded = _toggled || _focus.hasFocus;
    // 欄の中(チップ・∨・歯車)を押すのは「外」ではない(入力欄のフォーカスも外さない)。
    return TextFieldTapRegion(
      onTapOutside: _onTapOutside,
      child: LayoutBuilder(
        builder: (context, box) => RasqExpandableSearchBox(
          expanded: expanded,
          controller: widget.controller,
          focusNode: _focus,
          hintText: widget.hintText ?? context.l10n.searchHint,
          onSubmitted: widget.onSubmitted,
          onDropdownTap: () => setState(() => _toggled = !_toggled),
          // 畳んだ絞り込み中 (D-601): 有効な項目だけを右詰めの小さいチップで。押すと開く。
          barTrailing: !expanded && filter.dirty ? _ActiveFilterSummary(filter: filter, maxWidth: box.maxWidth.isFinite ? box.maxWidth * 0.55 : 200, onTap: () => setState(() => _toggled = true)) : null,
          filterChips: buildSortPeriodChips(
            filter: filter,
            onSortTap: (rect) async {
              final s = await _withMenu(() => showSearchSortMenu(manager, rect, filter.sort));
              if (s != null) update(ref.read(searchFilterProvider).copyWith(sort: s));
            },
            onPeriodTap: (rect) async {
              final p = await _withMenu(() => showSearchPeriodMenu(manager, rect, filter.period));
              if (p != null) update(ref.read(searchFilterProvider).copyWith(period: p));
            },
          ),
          genreChips: buildGenreChips(
            filter: filter,
            genreCandidates: widget.genreCandidates,
            onGenreToggle: (g) => update(ref.read(searchFilterProvider).toggleGenre(g)),
          ),
          onReset: filter.dirty ? () => update(SearchFilterState.initial) : null,
          trailing: RasqIconButton(
            icon: Icons.settings_outlined,
            size: 18,
            tooltip: context.l10n.searchSettings,
            onPressed: () => manager.showBottomSheet(
              id: 'search.settings',
              title: context.l10n.searchSettings,
              builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [
                RasqWarningListTile(title: ctx.l10n.searchSettingsTendency, onTap: () => _placeholder(manager, ctx.l10n.searchSettingsTendency)),
                RasqListTile(title: ctx.l10n.searchSettingsTrendPlugins, onTap: () => _placeholder(manager, ctx.l10n.searchSettingsTrendPlugins)),
                RasqListTile(title: ctx.l10n.searchSettingsCacheNetwork, onTap: () => _placeholder(manager, ctx.l10n.searchSettingsCacheNetwork)),
                // 最近の検索を消す。ジャンルのチップ(同時検索の履歴、D-600)もトレンドに戻る。
                RasqListTile(
                  key: const ValueKey('search.settings.clearHistory'),
                  title: ctx.l10n.searchSettingsClearHistory,
                  divider: false,
                  onTap: () {
                    ref.read(searchHistoryProvider.notifier).clear();
                    manager.close('search.settings');
                  },
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _placeholder(OverlayManager manager, String title) =>
      manager.showAlert(id: 'search.settings.placeholder', title: title, message: appL10n.searchSettingsComingSoon, confirmText: 'OK');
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
    final labels = [
      if (filter.sort != SearchSort.relevance) filter.sort.label,
      if (filter.period != SearchPeriod.all) filter.period.label,
      for (final g in filter.genres) '#$g',
    ];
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
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                for (final (i, t) in labels.indexed)
                  Container(
                    key: ValueKey('search.filter.summary.$i'),
                    margin: const EdgeInsets.only(left: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: ShapeDecoration(color: scheme.primaryContainer, shape: StadiumBorder(side: BorderSide(color: scheme.primary, width: 0.8))),
                    child: Text(t, style: TextStyle(fontSize: 10, height: 1.3, color: scheme.onPrimaryContainer)),
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
