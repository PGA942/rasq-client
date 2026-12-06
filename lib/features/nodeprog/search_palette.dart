import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

import '../../app/providers.dart';
import '../../l10n/l10n.dart';

/// 検索パレットの共通部品 (D-847)。ノード検索 (D-092) / コンポーネント追加パレット (D-122) /
/// アクションバーのプラグイン検索 (D-847) で同じ見た目にする: 検索ホームの入力欄
/// ([RasqExpandableSearchBox])+「並び替え」「ジャンル」のドロップダウンチップ + [RasqPluginTile] の列。
///
/// 検索欄。[expanded] で ∨ の下のチップの列を出す。[idPrefix] はドロップダウンの id の頭
/// (`<idPrefix>.sort` / `<idPrefix>.genre`)、[fowId] はそのドロップダウンの持ち主(パレットの FOW)。
class SearchPaletteBar extends ConsumerWidget {
  const SearchPaletteBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.expanded,
    required this.onToggle,
    required this.fowId,
    required this.idPrefix,
    required this.genres,
    required this.genre,
    required this.onGenre,
    this.genreChipEmptyLabel,
    this.hintText,
    this.leading,
    this.trailing,
    this.searchKey,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool expanded;
  final VoidCallback onToggle;
  final String fowId;
  final String idPrefix;

  /// ジャンル(先頭の '' = すべて)。
  final List<String> genres;

  /// 選んでいるジャンル('' = すべて)。
  final String genre;
  final ValueChanged<String> onGenre;

  /// 「すべて」を選んでいるときのチップの字(既定は「すべて」)。ノード検索は「辞書順」。
  final String? genreChipEmptyLabel;
  final String? hintText;

  /// 入力欄の左(ノード検索の RAi)。
  final Widget? leading;

  /// チップの列の末尾(⚙ など)。
  final Widget? trailing;

  /// 入力欄に付けるキー(テストで文字を入れる)。
  final Key? searchKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final manager = ref.read(overlayManagerProvider);
    final l = context.l10n;
    Widget box = RasqExpandableSearchBox(
      expanded: expanded,
      controller: controller,
      focusNode: focusNode,
      hintText: hintText ?? l.nodeprogEditorPaletteSearchHint,
      onDropdownTap: onToggle,
      filterChips: [
        RasqFilterChipItem(
          label: l.nodeprogEditorPaletteSortChip,
          dropdown: true,
          onAnchorTap: (rect) => manager.showDropdown<String>(
            id: '$idPrefix.sort',
            ownerId: fowId,
            anchor: rect,
            dense: true,
            items: [RasqDropdownItem(l.nodeprogEditorPaletteSortRelevance, 'relevance', checked: true)],
          ),
        ),
        RasqFilterChipItem(
          label: l.nodeprogEditorPaletteGenreChip(genre.isEmpty ? (genreChipEmptyLabel ?? l.nodeprogEditorPaletteGenreAll) : genre),
          dropdown: true,
          selected: genre.isNotEmpty,
          onAnchorTap: (rect) async {
            final pick = await manager.showDropdown<String>(
              id: '$idPrefix.genre',
              ownerId: fowId,
              anchor: rect,
              dense: true,
              items: [for (final g in genres) RasqDropdownItem(g.isEmpty ? l.nodeprogEditorPaletteGenreAll : g, g, checked: g == genre)],
            );
            if (pick != null) onGenre(pick);
          },
        ),
      ],
      trailing: trailing,
    );
    if (searchKey != null) box = KeyedSubtree(key: searchKey, child: box);
    if (leading == null) return box;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [leading!, const SizedBox(width: 2), Expanded(child: box)]);
  }
}

/// パレットの中身: 最小表示(折りたたみ、高さ 130 未満)では検索欄だけ、それ以外は検索欄 + タイルの列(区切り線つき)/ 空の表示。
class SearchPaletteBody extends StatelessWidget {
  const SearchPaletteBody({super.key, required this.bar, required this.itemCount, required this.itemBuilder, required this.emptyTitle, this.emptyHint, this.header});

  final Widget bar;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final String emptyTitle;
  final String? emptyHint;

  /// 検索欄と列のあいだ(読み込み中の帯など)。
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      if (c.maxHeight < 130) {
        return SingleChildScrollView(physics: const NeverScrollableScrollPhysics(), child: bar);
      }
      return Column(children: [
        bar,
        ?header,
        Expanded(
          child: itemCount == 0
              ? RasqEmptyView(title: emptyTitle, hint: emptyHint)
              : ListView.separated(
                  padding: const EdgeInsets.only(bottom: RasqSpacing.sm),
                  itemCount: itemCount,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: itemBuilder,
                ),
        ),
      ]);
    });
  }
}
