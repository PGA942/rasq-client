import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show SelectedContent;
import 'package:share_plus/share_plus.dart';

import '../../app/navigation.dart';
import '../../l10n/l10n.dart';

/// 文字を選べる範囲 + 選んだときのメニュー(ユーザー指定 2026-11-26「文字選択で、ほかの選択肢(検索したり、ほかのアプリに共有したり)」)。
/// 端末の既定のメニュー(コピー / すべて選択 など)の後ろに「検索」(選んだ文字で検索のタイムライン)と「共有」(ほかのアプリへ)を足す。
class RasqSelectionArea extends StatefulWidget {
  const RasqSelectionArea({super.key, required this.child});
  final Widget child;

  @override
  State<RasqSelectionArea> createState() => _RasqSelectionAreaState();
}

class _RasqSelectionAreaState extends State<RasqSelectionArea> {
  String _selected = '';

  @override
  Widget build(BuildContext context) => SelectionArea(
        onSelectionChanged: (SelectedContent? c) => _selected = c?.plainText ?? '',
        contextMenuBuilder: (context, state) {
          final text = _selected.trim();
          final items = [
            ...state.contextMenuButtonItems,
            if (text.isNotEmpty) ...[
              ContextMenuButtonItem(
                label: context.l10n.postSelectionSearch,
                onPressed: () {
                  state.hideToolbar();
                  context.pushTrend(text.length > 100 ? text.substring(0, 100) : text);
                },
              ),
              // 端末の既定のメニューに共有があれば、そちらを使う(二つ並べない)。
              if (!state.contextMenuButtonItems.any((i) => i.type == ContextMenuButtonType.share))
              ContextMenuButtonItem(
                label: context.l10n.postSelectionShare,
                onPressed: () {
                  state.hideToolbar();
                  unawaited(SharePlus.instance.share(ShareParams(text: text)));
                },
              ),
            ],
          ];
          return AdaptiveTextSelectionToolbar.buttonItems(anchors: state.contextMenuAnchors, buttonItems: items);
        },
        child: widget.child,
      );
}
