import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';

import '../../l10n/l10n.dart';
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
class ComposerToolOrderEditor extends ConsumerWidget {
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
  Widget build(BuildContext context, WidgetRef ref) {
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
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(RasqSpacing.page, 0, RasqSpacing.page, 4),
        child: Row(children: [
          Expanded(child: Text(l.composeToolReorderHint, style: RasqTypography.caption.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant))),
          TextButton(key: const ValueKey('composer.toolReorder.reset'), onPressed: () => store.set('toolOrder', null), child: Text(l.composeToolReorderReset)),
        ]),
      ),
      ReorderableListView(
        key: const ValueKey('composer.toolReorder.list'),
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        buildDefaultDragHandles: false,
        onReorderItem: (from, to) {
          final next = [...order];
          final id = next.removeAt(from);
          next.insert(to, id);
          store.set('toolOrder', next);
        },
        children: [
          for (var i = 0; i < order.length; i++)
            ListTile(
              key: ValueKey('composer.toolReorder.${order[i]}'),
              dense: true,
              leading: Icon(iconOf(order[i])),
              title: Text(label(order[i])),
              trailing: ReorderableDragStartListener(index: i, child: const Icon(Icons.drag_handle)),
            ),
        ],
      ),
    ]);
  }
}
