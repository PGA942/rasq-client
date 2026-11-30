import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';

import '../../l10n/l10n.dart';
import '../home/action_order_tiles.dart';
import '../settings/settings_dsl.dart' show settingsAreaProvider;

/// コンポーザーの設定の置き場(自動のアカウント選択などと同じ)。
const composerPrefsArea = 'composer.prefs';

/// コンポーザーのツールバーの道具(既定の並び、D-779)。
const composerToolIds = ['camera', 'image', 'video', 'cw', 'poll', 'emoji', 'textPlugins', 'mfm', 'preview', 'options'];

/// 保存した並び [saved](道具の id の list)→ 使う並び: 知らないもの・重なりは捨て、足りないものは既定の位置の順で後ろに。
List<String> composerToolOrder(Object? saved) {
  final s = <String>[];
  if (saved is List) {
    for (final x in saved) {
      if (x is String && composerToolIds.contains(x) && !s.contains(x)) s.add(x);
    }
  }
  return [...s, for (final id in composerToolIds) if (!s.contains(id)) id];
}

/// 道具の並び替え (D-779 → D-780、ユーザー指定 2026-11-30「ツールの並び替えは『投稿先のカスタマイズ』で行う」): つまんで動かす
/// (すぐ保存)、「元の並びに戻す」。投稿先のカスタマイズのページの下に置く(アカウントに依らず 1 つ)。
class ComposerToolOrderEditor extends ConsumerStatefulWidget {
  const ComposerToolOrderEditor({super.key});

  static IconData iconOf(String id) => switch (id) {
        'camera' => Icons.photo_camera_outlined,
        'image' => Icons.image_outlined,
        'video' => Icons.videocam_outlined,
        'cw' => Icons.visibility_outlined,
        'poll' => Icons.poll_outlined,
        'emoji' => Icons.emoji_emotions_outlined,
        'textPlugins' => Icons.extension_outlined,
        'mfm' => Icons.code,
        'preview' => Icons.preview_outlined,
        _ => Icons.public,
      };

  @override
  ConsumerState<ComposerToolOrderEditor> createState() => _ComposerToolOrderEditorState();
}

class _ComposerToolOrderEditorState extends ConsumerState<ComposerToolOrderEditor> {
  static const _dragPrefix = 'composer.tool:';
  bool _dragging = false;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final store = ref.read(settingsAreaProvider(composerPrefsArea).notifier);
    final order = composerToolOrder((ref.watch(settingsAreaProvider(composerPrefsArea)).value ?? const {})['toolOrder']);
    String label(String id) => switch (id) {
          'camera' => l.composeToolCamera,
          'image' => l.composeToolImage,
          'video' => l.composeToolVideo,
          'cw' => l.composeToolCw,
          'poll' => l.composeToolPoll,
          'emoji' => l.composeToolEmoji,
          'textPlugins' => l.composeToolTextPlugins,
          'mfm' => l.composeToolDecoration,
          'preview' => l.composePreview,
          _ => l.composeToolOptions,
        };
    final scheme = Theme.of(context).colorScheme;

    Widget tile(String id) {
      final face = ActionOrderTileFace(child: Icon(ComposerToolOrderEditor.iconOf(id), size: 28, color: scheme.onSurface));
      final name = label(id);
      return LongPressDraggable<String>(
        key: ValueKey('composer.toolReorder.$id'),
        data: '$_dragPrefix$id',
        delay: actionOrderDragDelay,
        onDragStarted: () => setState(() => _dragging = true),
        onDragEnd: (_) {
          if (mounted) setState(() => _dragging = false);
        },
        feedback: Material(color: Colors.transparent, child: Opacity(opacity: 0.85, child: face)),
        childWhenDragging: Opacity(opacity: 0.3, child: face),
        child: Semantics(label: name, child: Tooltip(message: name, excludeFromSemantics: true, child: face)),
      );
    }

    Widget gap(int index) => ActionOrderGap(
          key: ValueKey('composer.toolReorder.gap.$index'),
          dragging: _dragging,
          accepts: (data) => data.startsWith(_dragPrefix),
          onDrop: (data) {
            final next = [...order];
            if (moveActionToGap(next, data.substring(_dragPrefix.length), index)) {
              store.set('toolOrder', next);
            }
          },
        );

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(RasqSpacing.page, 0, RasqSpacing.page, RasqSpacing.xs),
        child: Row(children: [
          Expanded(child: Text(l.composeToolReorderHint, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant))),
          TextButton(key: const ValueKey('composer.toolReorder.reset'), onPressed: () => store.set('toolOrder', null), child: Text(l.composeToolReorderReset)),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page),
        child: Wrap(
          key: const ValueKey('composer.toolReorder.list'),
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: RasqSpacing.xs,
          children: [for (var i = 0; i < order.length; i++) ...[gap(i), tile(order[i])], gap(order.length)],
        ),
      ),
    ]);
  }
}
