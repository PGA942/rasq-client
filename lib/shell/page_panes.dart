import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

import '../app/providers.dart' show overlayManagerProvider;
import 'column_layout.dart';
import 'nav.dart';
import 'third_column.dart' show PaneScope;

/// 全画面のページを 2 カラムに分ける (D-925)。幅の広い画面(タブレットのシェルと同じ ≥840dp)だけ。狭い画面では [narrow] を出す。
///
/// 幅はシェルの第2 / 第3カラムと同じ比(設定「カラムの幅」、[splitColumns])。[leftLarge] = 左を大型カラムにする(ストアのホーム)。
/// 既定は設定の画面と同じ「左 = 小型、右 = 大型」(ブックマーク / リスト / カレンダー)。
///
/// FOW もカラムに揃う: 開いている間はこの 2 つのカラムを FOW の列スロットとして出し([pagePanesFowSlots])、右のカラムの中から開いた
/// FOW は右に付く(右は [PaneScope] で包む = [fowColumnOf] が 1)。
class RasqPagePanes extends ConsumerStatefulWidget {
  const RasqPagePanes({super.key, required this.left, required this.right, required this.narrow, this.leftLarge = false});

  final Widget left;
  final Widget right;

  /// 幅の狭い画面で出すもの(これまでの 1 カラムの画面)。
  final Widget narrow;
  final bool leftLarge;

  /// 2 カラムで出す幅か。
  static bool wideAt(BuildContext context) => usesTabletShell(MediaQuery.sizeOf(context).width);

  @override
  ConsumerState<RasqPagePanes> createState() => _RasqPagePanesState();
}

class _PanesRegistration {
  _PanesRegistration(this.route, this.slots);
  final ModalRoute<Object?>? route;
  final List<FowColumnSlot> Function() slots;
}

final _registrations = <_PanesRegistration>[];

/// いま見えている 2 カラムのページの FOW の列スロット (D-925)。無ければ null(シェルのものを使う)。
/// 2 カラムのページの上に別のページが重なっていれば(ルートがいちばん上でない)、そのページのものは使わない。
List<FowColumnSlot>? pagePanesFowSlots() {
  for (final r in _registrations.reversed) {
    if (r.route != null && !r.route!.isCurrent) continue;
    final slots = r.slots();
    if (slots.isNotEmpty) return slots;
  }
  return null;
}

class _RasqPagePanesState extends ConsumerState<RasqPagePanes> {
  final _leftKey = GlobalKey();
  final _rightKey = GlobalKey();
  _PanesRegistration? _reg;

  List<FowColumnSlot> _slots() {
    Rect? rectOf(GlobalKey k) {
      final box = k.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.attached || !box.hasSize) return null;
      return box.localToGlobal(Offset.zero) & box.size;
    }

    final l = rectOf(_leftKey);
    final r = rectOf(_rightKey);
    if (l == null || r == null) return const [];
    return [FowColumnSlot(x: l.left, width: l.width), FowColumnSlot(x: r.left, width: r.width)];
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_reg == null) {
      _reg = _PanesRegistration(ModalRoute.of(context), _slots);
      _registrations.add(_reg!);
    }
  }

  @override
  void dispose() {
    _registrations.remove(_reg);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final manager = ref.watch(overlayManagerProvider);
    final layout = ref.watch(columnLayoutProvider);
    return LayoutBuilder(builder: (context, constraints) {
      if (!usesTabletShell(constraints.maxWidth)) return widget.narrow;
      final split = splitColumns(constraints.maxWidth, layout);
      final leftW = widget.leftLarge ? split.large : split.small;
      final scheme = Theme.of(context).colorScheme;
      return Row(key: const ValueKey('pagePanes'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PagePaneWidth(
          key: _leftKey,
          width: leftW,
          child: FowStickPadding(manager: manager, child: KeyedSubtree(key: const ValueKey('pagePanes.left'), child: widget.left)),
        ),
        Expanded(
          child: Container(
            key: _rightKey,
            decoration: BoxDecoration(border: Border(left: BorderSide(color: scheme.outlineVariant))),
            child: ClipRect(
              child: PaneScope(
                entry: null,
                child: FowStickPadding(manager: manager, column: 1, child: KeyedSubtree(key: const ValueKey('pagePanes.right'), child: widget.right)),
              ),
            ),
          ),
        ),
      ]);
    });
  }
}

/// 2 カラムの左に並べる選択のタイル (D-925)。ブックマーク / リストの「すべて」やアカウントごと、カレンダーの月など。
class RasqPaneTile extends StatelessWidget {
  const RasqPaneTile({super.key, required this.title, required this.selected, required this.onTap, this.leading, this.subtitle});
  final String title;
  final String? subtitle;
  final Widget? leading;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.sm, vertical: 2),
      child: Material(
        color: selected ? scheme.primary.withValues(alpha: 0.14) : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.md, vertical: RasqSpacing.sm),
            child: Row(children: [
              if (leading != null) ...[leading!, const SizedBox(width: RasqSpacing.sm)],
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: RasqTypography.body.copyWith(fontWeight: selected ? FontWeight.w700 : FontWeight.w500, color: selected ? scheme.primary : scheme.onSurface)),
                  if (subtitle != null) Text(subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
