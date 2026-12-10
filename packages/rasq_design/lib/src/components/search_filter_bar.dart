import 'package:flutter/material.dart';

import '../tokens/sizes.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';
import '../l10n/design_l10n.dart';

/// One chip of the search filter area. Dropdown-style chips get the tap
/// anchor rect (for the Overlay-Manager dropdown); toggle chips just flip.
@immutable
class RasqFilterChipItem {
  const RasqFilterChipItem({
    required this.label,
    this.id,
    this.selected = false,
    this.dropdown = false,
    this.onTap,
    this.onAnchorTap,
  });

  final String label;
  final String? id;

  /// Filled style (適用中のフィルタが常に見える).
  final bool selected;

  /// Appends a `∨` and reports the anchor rect via [onAnchorTap].
  ///
  /// [onTap] と [onAnchorTap] を両方渡すと、押す場所で分かれる (rasq-client D-877): `∨` の部分 = [onAnchorTap](選ぶ)、
  /// それ以外 = [onTap](前の選び方 / 出さない、の切り替えなど)。片方だけなら、どこを押してもそれ。
  final bool dropdown;
  final VoidCallback? onTap;
  final ValueChanged<Rect>? onAnchorTap;

  bool get splitsChevron => dropdown && onTap != null && onAnchorTap != null;
}

/// スタジアム形(両端が丸い)フィルタチップ。展開タイルの中に**入れ子**で
/// 置かれる(角丸タイル内のさらに丸いボタン、2026-08-25 レビュー)。
class RasqFilterChip extends StatelessWidget {
  const RasqFilterChip({super.key, required this.item});
  final RasqFilterChipItem item;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final selected = item.selected;
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      child: Builder(
        builder: (ctx) => Material(
          color: selected ? scheme.primaryContainer : Colors.transparent,
          shape: StadiumBorder(side: BorderSide(color: selected ? scheme.primary : scheme.outline)),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: () {
              if (item.splitsChevron) {
                item.onTap!();
              } else if (item.onAnchorTap != null) {
                final box = ctx.findRenderObject() as RenderBox;
                item.onAnchorTap!(box.localToGlobal(Offset.zero) & box.size);
              } else {
                item.onTap?.call();
              }
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 32, minWidth: RasqSizes.minTap),
              child: Padding(
                padding: EdgeInsets.only(left: RasqSpacing.md, right: item.splitsChevron ? 0 : RasqSpacing.md, top: 6, bottom: 6),
                child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(item.label, style: RasqTypography.count.copyWith(color: selected ? scheme.onPrimaryContainer : scheme.onSurface)),
                  if (item.splitsChevron)
                    // `∨` だけを押す場所にする(チップの高さいっぱい、左右に少し広げる)。
                    GestureDetector(
                      key: const ValueKey('filterChip.chevron'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        final box = ctx.findRenderObject() as RenderBox;
                        item.onAnchorTap!(box.localToGlobal(Offset.zero) & box.size);
                      },
                      child: Padding(
                        padding: const EdgeInsets.only(left: 6, right: RasqSpacing.md),
                        child: Icon(Icons.keyboard_arrow_down, size: 16, color: selected ? scheme.onPrimaryContainer : scheme.onSurfaceVariant),
                      ),
                    )
                  else if (item.dropdown)
                    Icon(Icons.keyboard_arrow_down, size: 16, color: selected ? scheme.onPrimaryContainer : scheme.onSurfaceVariant),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 検索ボックス一体型のフィルタ UI (D-021 改, 2026-08-25 レビュー反映)。
///
/// 折りたたみ時は丸い検索バー。**展開すると入力欄が下方向に伸び、同じ角丸
/// タイルの中に**ソート/期間チップと、入れ子のスタジアム形ジャンルボタンが
/// 入る(検索バーの下に別 UI がぶら下がる形はやめた)。展開条件はホスト側
/// (フォーカス中 / ∨ トグル / フィルタ適用中)。
class RasqExpandableSearchBox extends StatelessWidget {
  const RasqExpandableSearchBox({
    super.key,
    required this.expanded,
    this.controller,
    this.focusNode,
    this.hintText,
    this.readOnly = false,
    this.onSubmitted,
    this.onTap,
    this.onDropdownTap,
    this.filterChips = const [],
    this.genreChips = const [],
    this.onReset,
    this.trailing,
    this.barTrailing,
    this.below,
    this.onClear,
    this.barBelow,
  });

  final bool expanded;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  /// 入力欄の薄い字。省略すると「検索」(表示の言語で、D-484)。
  final String? hintText;
  final bool readOnly;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onTap;

  /// 先頭の `∨`(フィルタ部のトグル)。
  final VoidCallback? onDropdownTap;

  /// 並び替え/期間などのドロップダウンチップ。
  final List<RasqFilterChipItem> filterChips;

  /// ジャンルのトグルチップ(スタジアム形、Wrap で折り返し)。
  final List<RasqFilterChipItem> genreChips;

  /// フィルタ適用中のみ渡す(「リセット」を出す)。
  final VoidCallback? onReset;

  /// フィルタ行末尾の固定ウィジェット(⚙ など)。
  final Widget? trailing;

  /// 入力欄の右端(既定は左の ∨ と釣り合う空き)。TL の検索の「i / N」と ↑↓ など (D-341)。
  final Widget? barTrailing;

  /// 展開部の、チップの行の下に置くもの(検索欄の最近の人・履歴 / トレンドの言葉、D-608)。
  final Widget? below;

  /// 入力欄に字があるときだけ出す × (D-608)。押すと消す。null = 出さない。
  final VoidCallback? onClear;

  /// 入力欄のすぐ下に、開いていなくても出すもの(添付したファイルの行、D-620)。
  final Widget? barBelow;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const barHeight = RasqSizes.searchBarHeight;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        border: Border.all(color: scheme.onSurface, width: 1.2),
        // 畳んでいるときは丸い検索バー。開いたら角丸の枠 (D-623。D-608 では角なしにしていた)。
        borderRadius: BorderRadius.circular(expanded ? RasqSizes.radiusMd : barHeight),
        color: scheme.surface,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          height: barHeight,
          child: Row(children: [
            SizedBox(
              width: RasqSizes.minTap,
              height: barHeight,
              child: InkWell(
                onTap: onDropdownTap,
                child: AnimatedRotation(
                  duration: const Duration(milliseconds: 160),
                  turns: expanded ? 0.5 : 0,
                  child: Icon(Icons.keyboard_arrow_down, size: 20, color: scheme.onSurface),
                ),
              ),
            ),
            Expanded(
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                readOnly: readOnly,
                onSubmitted: onSubmitted,
                onTap: onTap,
                textAlign: barTrailing == null ? TextAlign.center : TextAlign.start,
                style: Theme.of(context).textTheme.bodySmall,
                decoration: InputDecoration(
                  hintText: hintText ?? context.designL10n.designSearchHint,
                  isCollapsed: true,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              ),
            ),
            // × (D-608): 字があるときだけ。
            if (onClear != null && controller != null)
              ListenableBuilder(
                listenable: controller!,
                builder: (context, _) => controller!.text.isEmpty
                    ? const SizedBox.shrink()
                    : SizedBox(
                        key: const ValueKey('rasq.search.clear'),
                        width: RasqSizes.minTap,
                        height: barHeight,
                        child: InkWell(onTap: onClear, child: Icon(Icons.close, size: 18, color: scheme.onSurfaceVariant, semanticLabel: context.designL10n.designSearchClear)),
                      ),
              ),
            barTrailing ?? (onClear != null && controller != null ? ListenableBuilder(listenable: controller!, builder: (context, _) => SizedBox(width: controller!.text.isEmpty ? RasqSizes.minTap : 0)) : const SizedBox(width: RasqSizes.minTap)),
          ]),
        ),
        ?barBelow,
        AnimatedSize(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: !expanded
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(RasqSpacing.md, 0, RasqSpacing.sm, RasqSpacing.sm),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Divider(height: 1, color: scheme.outlineVariant),
                    const SizedBox(height: RasqSpacing.sm),
                    Row(children: [
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(children: [
                            for (final chip in filterChips) Padding(padding: const EdgeInsets.only(right: RasqSpacing.sm), child: RasqFilterChip(key: chip.id == null ? null : ValueKey(chip.id!), item: chip)),
                            ?switch (onReset) { null => null, final reset => RasqFilterChip(item: RasqFilterChipItem(label: context.designL10n.designFilterReset, onTap: reset)) },
                          ]),
                        ),
                      ),
                      ?trailing,
                    ]),
                    if (below case final b?) ...[const SizedBox(height: RasqSpacing.sm), b],
                    if (genreChips.isNotEmpty) ...[
                      const SizedBox(height: RasqSpacing.sm),
                      Wrap(spacing: RasqSpacing.sm, runSpacing: RasqSpacing.xs, children: [
                        for (final g in genreChips) RasqFilterChip(item: g),
                      ]),
                    ],
                  ]),
                ),
        ),
      ]),
    );
  }
}
