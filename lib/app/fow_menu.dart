import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

import 'providers.dart';

/// ボタンに付く、見出しの無い FOW の選択肢を開く (D-659)。Material の DropdownButton / PopupMenuButton は使わない。
/// [tetherIcon] = アイコンのボタンなら、そのアイコン(ボタンにつながった形、D-513)。
Future<T?> showFowMenu<T>(BuildContext context, {required String id, required List<RasqDropdownItem<T>> items, Widget? tetherIcon}) {
  // ProviderScope は押したときだけ要る(部品だけを描く見本やテストでは要らない)。
  final manager = ProviderScope.containerOf(context, listen: false).read(overlayManagerProvider);
  final box = context.findRenderObject()! as RenderBox;
  return manager.showDropdown<T>(id: id, anchor: box.localToGlobal(Offset.zero) & box.size, items: items, tetherAnchorChild: tetherIcon);
}

/// いまの値 + ∨。押すと、ボタンに付く選択肢の FOW (D-659、前は DropdownButton)。
class FowSelect<T> extends StatelessWidget {
  const FowSelect({super.key, required this.id, required this.value, required this.items, required this.onChanged, this.style});

  final String id;
  final T value;
  final List<(T, String)> items;
  final ValueChanged<T> onChanged;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final label = items.where((e) => e.$1 == value).firstOrNull?.$2 ?? '';
    Widget face() => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 36),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.xs),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Flexible(child: Text(label, style: style, maxLines: 1, overflow: TextOverflow.ellipsis)),
            const SizedBox(width: 2),
            const Icon(Icons.keyboard_arrow_down, size: 18),
          ]),
        ),
      );
    return InkWell(
      borderRadius: BorderRadius.circular(RasqSizes.radiusSm),
      onTap: () async {
        // 値を index で受け取る(null や同じ文の値でも取り違えない)。
        final i = await showFowMenu<int>(context, id: id, tetherIcon: face(), items: [for (final (i, e) in items.indexed) RasqDropdownItem<int>(e.$2, i, checked: e.$1 == value)]);
        if (i != null) onChanged(items[i].$1);
      },
      child: face(),
    );
  }
}
