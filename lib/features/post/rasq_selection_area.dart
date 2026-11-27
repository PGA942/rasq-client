import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show SelectedContent;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../l10n/l10n.dart';
import '../notifications/notification_mute.dart';
import '../onboarding/sns_discover_screen.dart' show DiscoverCapture;
import '../settings/blocked_words.dart' show blockedWordsActionsProvider;

/// 文字を選べる範囲 + 選んだときのメニュー(ユーザー指定 2026-11-26「文字選択で、ほかの選択肢(検索したり、ほかのアプリに共有したり)」)。
/// 端末の既定のメニュー(コピー / すべて選択 など)の後ろに足す:
/// - 「検索」(D-725 で選ぶ形に): 検索のタイムライン / SNS サービスを探す(投稿・画像から・人から・RAi に聞く)。
/// - 「単語ミュート」(ブロックしたワードに足す、D-615)・「単語通知ミュート」(通知のミュートに足す、D-725)。
/// - 「共有」(ほかのアプリへ。端末の既定にあればそちら)。
class RasqSelectionArea extends ConsumerStatefulWidget {
  const RasqSelectionArea({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<RasqSelectionArea> createState() => _RasqSelectionAreaState();
}

/// 選んだ文字の扱い: 前後の空白を落とし、続く空白は 1 つに、長すぎれば 100 文字まで。
String selectionQuery(String text) {
  final t = text.trim().replaceAll(RegExp(r'\s+'), ' ');
  return t.length > 100 ? t.substring(0, 100) : t;
}

class _RasqSelectionAreaState extends ConsumerState<RasqSelectionArea> {
  String _selected = '';

  /// 「検索」のメニュー(選んだ文字の近くに出す)。
  Future<void> _search(Offset anchor, String text) async {
    final l = context.l10n;
    final pick = await ref.read(overlayManagerProvider).showDropdown<String>(id: 'selection.search', anchor: Rect.fromLTWH(anchor.dx, anchor.dy, 1, 1), dense: true, items: [
      RasqDropdownItem(l.postSelectionSearchTimeline, 'tl'),
      RasqDropdownItem(l.postSelectionDiscoverContent, 'content'),
      RasqDropdownItem(l.postSelectionDiscoverPeople, 'people'),
      RasqDropdownItem(l.postSelectionDiscoverAsk, 'ask'),
    ]);
    if (pick == null || !mounted) return;
    final q = Uri.encodeQueryComponent(text);
    switch (pick) {
      case 'tl':
        context.pushTrend(text);
      case 'content':
        unawaited(context.push(Routes.snsDiscoverContent, extra: DiscoverCapture(text: text)));
      case 'people':
        unawaited(context.push('${Routes.snsDiscoverPeople}?q=$q'));
      case 'ask':
        unawaited(context.push('${Routes.snsDiscoverAsk}?q=$q'));
    }
  }

  Future<void> _muteWord(String text, {required bool notifications}) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l = context.l10n;
    if (notifications) {
      await ref.read(notificationMuteActionsProvider).addWord(text);
    } else {
      await ref.read(blockedWordsActionsProvider).add(text);
    }
    messenger?.showSnackBar(SnackBar(content: Text(notifications ? l.postSelectionMutedWordNotif(text) : l.postSelectionMutedWord(text))));
  }

  @override
  Widget build(BuildContext context) => SelectionArea(
        onSelectionChanged: (SelectedContent? c) => _selected = c?.plainText ?? '',
        contextMenuBuilder: (context, state) {
          final text = selectionQuery(_selected);
          final l = context.l10n;
          final items = [
            ...state.contextMenuButtonItems,
            if (text.isNotEmpty) ...[
              ContextMenuButtonItem(
                label: l.postSelectionSearch,
                onPressed: () {
                  final anchor = state.contextMenuAnchors.primaryAnchor;
                  state.hideToolbar();
                  unawaited(_search(anchor, text));
                },
              ),
              ContextMenuButtonItem(
                label: l.postSelectionMuteWord,
                onPressed: () {
                  state.hideToolbar();
                  unawaited(_muteWord(text, notifications: false));
                },
              ),
              ContextMenuButtonItem(
                label: l.postSelectionMuteWordNotif,
                onPressed: () {
                  state.hideToolbar();
                  unawaited(_muteWord(text, notifications: true));
                },
              ),
              // 端末の既定のメニューに共有があれば、そちらを使う(二つ並べない)。
              if (!state.contextMenuButtonItems.any((i) => i.type == ContextMenuButtonType.share))
                ContextMenuButtonItem(
                  label: l.postSelectionShare,
                  onPressed: () {
                    state.hideToolbar();
                    unawaited(SharePlus.instance.share(ShareParams(text: _selected.trim())));
                  },
                ),
            ],
          ];
          return AdaptiveTextSelectionToolbar.buttonItems(anchors: state.contextMenuAnchors, buttonItems: items);
        },
        child: widget.child,
      );
}
