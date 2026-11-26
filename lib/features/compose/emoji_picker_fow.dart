import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

import '../../app/providers.dart';
import '../../l10n/l10n.dart';
import 'package:rasq_design/rasq_design.dart';
import '../home/reaction_history.dart';
import 'compose_providers.dart';
import 'emoji_prediction.dart';
import 'emoji_presets.dart';
import 'emoji_panel.dart';

/// 絵文字ピッカー FOW (widget type): docked, resizable, content behind stays
/// interactive. One entry point for両方の用途 —
/// * カーソルのあるテキストフィールドへ挿入(コンポーザーの子FOW)
/// * 投稿へのリアクション入力(リアクションボタン長押し)
const emojiPickerFowId = 'fow.emoji';

Future<void> openEmojiPicker(
  WidgetRef ref, {
  required ValueChanged<String> onPick,
  String? ownerId,
  bool closeOnPick = false,
  bool compact = false,
  String? title,
  String? predictionContext,
  Map<String, int> existingReactions = const {},
  Widget? actionBar,
  int column = 0,
  Rect? anchor,
  // ボタンにつながった形で出す (D-517): [anchor] と組で、首の中に描くボタンの見た目。null なら従来のアンカー付き(D-065)。
  Widget? anchorChild,
  TetherSide preferredSide = TetherSide.below,
  // どのアカウントのカスタム絵文字を出すか (D-278)。null = いま表示しているアカウント。
  String? accountKey,
  // ステッカーのピッカーとして使う (D-273)。
  List<EmojiPanelSticker>? stickers,
}) async {
  final manager = ref.read(overlayManagerProvider);
  // The compact and expanded picker share their owner, anchor and overlay entry.
  final reaction = actionBar != null;
  final resolvedTitle = title ?? appL10n.composeEmojiPickerTitle;
  final spec = FowSpec(
    type: FowPanelType.widget,
    initialHeightFactor: 0.4,
    minHeightFactor: 0.25,
    maxHeightFactor: 0.8,
    title: reaction ? null : resolvedTitle,
    cancelText: reaction ? null : appL10n.composeEmojiPickerClose,
    dockAboveFooter: true,
    showHandle: !reaction,
    // 横ドッキング (D-062): 開いた側のカラムに揃う。ヘッダー(FowMoveGrip)を
    // 掴んで左右カラムへ移動でき、壁へ 50px めり込ませると壁付けピンになる。
    columnIndex: column,
  );
  // 実物アクションボタンへのアンカー (D-065): リアクション長押しはボタンの
  // 矩形を受け取り、基本下付き(余白不足で上付き)で張り付く。縦ドラッグで
  // 反転、別カラムへ動かすと壁付き表示へ。
  spec.anchor = anchor;
  if (anchor != null && anchorChild != null) {
    spec.tether = FowTether(anchorChild: anchorChild, preferredSide: preferredSide, width: 380, fitContent: compact);
  }
  spec.chromeHidden = compact;
  await manager.showFow<void>(
    id: emojiPickerFowId,
    ownerId: ownerId,
    semanticsLabel: resolvedTitle,
    // 同手法化 (D-051): 角丸枠 + フッター上にドック + **余白クリックで消失**
    // (ポップアップは出ない)。
    barrierBehavior: OverlayBarrierBehavior.dismissDiscard,
    spec: spec,
    builder: (ctx, handle) => ValueListenableBuilder<int>(
      valueListenable: spec.geometryRev,
      builder: (_, _, _) {
        if (spec.chromeHidden) {
          return Consumer(builder: (context, pickerRef, _) {
            final custom = pickerRef.watch(customEmojisForProvider(accountKey)).value ?? const [];
            bool usable(String e) => !e.startsWith(':') || quickEmojiUrl(e, custom) != null;
            final presets = pickerRef.watch(quickEmojisProvider).where(usable).toSet().take(9).toList();
            final predicted = predictEmojis(context: predictionContext ?? '', custom: custom,
              history: pickerRef.watch(reactionHistoryProvider).value ?? const {}, existingReactions: existingReactions,
              recent: pickerRef.watch(recentEmojiProvider), max: null,
            ).where((e) => usable(e) && !presets.contains(e)).take(9).toList();
            return HoldSlidePicker<String>(
              anchor: anchor, layout: HoldSlideLayout.grid, groupBreak: predicted.length,
              expandLabel: context.l10n.quickPickEmojiMore,
              onExpand: () {
                spec.chromeHidden = false;
                spec.tether = FowTether(anchorChild: anchorChild, preferredSide: preferredSide, width: 380);
                spec.geometryRev.value++;
              },
              onCancel: handle.cancel,
              onSelect: (e) {
                pickerRef.read(recentEmojiProvider.notifier).push(e);
                onPick(e);
                handle.close();
              },
              items: [
                for (final e in [...predicted, ...presets]) HoldSlideItem(value: e, key: ValueKey('quickEmoji.$e'),
                  label: emojiShortName(e), builder: (_, _) => RasqCustomEmoji(url: quickEmojiUrl(e, custom), fallbackText: e, height: 26)),
              ],
            );
          });
        }
        return EmojiPanel(
          accountKey: accountKey,
          predictionContext: predictionContext,
          existingReactions: existingReactions,
          actionBar: actionBar,
          stickers: stickers,
          spec: actionBar == null ? null : spec,
          onPick: (e) {
            onPick(e);
            if (closeOnPick) handle.close(result: e);
          },
        );
      },
    ),
  );
}

void closeEmojiPicker(WidgetRef ref) => ref.read(overlayManagerProvider).close(emojiPickerFowId);
