import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';

import '../../l10n/l10n.dart';
import '../../shell/headers.dart';
import '../home/reaction_history.dart';
import '../settings/settings_dsl.dart';
import 'compose_providers.dart';
import 'emoji_picker_fow.dart';
import 'emoji_presets.dart';

export 'emoji_presets.dart';

/// 設定 → すぐ選べる絵文字 (D-512)。並べ替え(掴んで動かす)/ 外す / 追加(ピッカー全体から選ぶ)/ 既定に戻す。
class QuickEmojiSettingsScreen extends ConsumerWidget {
  const QuickEmojiSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final emojis = ref.watch(quickEmojisProvider);
    final custom = ref.watch(customEmojisProvider).value;
    final saved = ref.watch(settingsAreaProvider(reactionSettingsArea)).value?[quickEmojisSettingsKey] != null;
    return Scaffold(
      appBar: RasqPageHeader(title: l.quickPickEmojiTitle),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        RasqCaption(l.quickPickSettingsCaption, padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.md, RasqSpacing.page, RasqSpacing.sm)),
        Expanded(
          child: emojis.isEmpty
              ? Padding(padding: const EdgeInsets.all(RasqSpacing.page), child: Text(l.quickPickSettingsEmpty, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)))
              : ReorderableListView(
                  key: const ValueKey('quickEmoji.settings.list'),
                  onReorderItem: (from, to) {
                    final next = [...emojis];
                    final e = next.removeAt(from);
                    next.insert(to, e);
                    setQuickEmojis(ref, next);
                  },
                  children: [
                    for (final e in emojis)
                      ListTile(
                        key: ValueKey('quickEmoji.settings.$e'),
                        leading: SizedBox(width: 32, child: Center(child: RasqCustomEmoji(url: quickEmojiUrl(e, custom), fallbackText: e, height: 26))),
                        title: Text(emojiShortName(e), style: RasqTypography.body.copyWith(color: scheme.onSurfaceVariant)),
                        trailing: IconButton(
                          key: ValueKey('quickEmoji.settings.remove.$e'),
                          icon: const Icon(Icons.remove_circle_outline),
                          tooltip: l.quickPickSettingsRemove(emojiShortName(e)),
                          onPressed: () => setQuickEmojis(ref, [for (final x in emojis) if (x != e) x]),
                        ),
                      ),
                  ],
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(RasqSpacing.page),
          child: Row(children: [
            Expanded(
              child: FilledButton.icon(
                key: const ValueKey('quickEmoji.settings.add'),
                icon: const Icon(Icons.add_reaction_outlined),
                label: Text(l.quickPickSettingsAdd),
                onPressed: emojis.length >= quickEmojisMax
                    ? null
                    : () => openEmojiPicker(ref, title: l.quickPickSettingsAdd, onPick: (e) {
                          final now = ref.read(quickEmojisProvider);
                          if (!now.contains(e) && now.length < quickEmojisMax) unawaited(setQuickEmojis(ref, [...now, e]));
                        }),
              ),
            ),
            if (saved) ...[
              const SizedBox(width: RasqSpacing.sm),
              TextButton(key: const ValueKey('quickEmoji.settings.reset'), onPressed: () => setQuickEmojis(ref, null), child: Text(l.quickPickSettingsReset)),
            ],
          ]),
        ),
      ]),
    );
  }
}
