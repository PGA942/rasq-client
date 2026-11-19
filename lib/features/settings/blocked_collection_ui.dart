import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

import '../../app/providers.dart';
import '../plugins/slot_plugins.dart' show rootMessengerKeyProvider;
import '../../l10n/l10n.dart';
import 'blocked_collections.dart';

/// ブロックしたリスト / クリップを開いたとき (D-616): 中身は出さず、解除の口だけ。
class BlockedCollectionView extends ConsumerWidget {
  const BlockedCollectionView({super.key, required this.entryKey});
  final String entryKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          RasqEmptyView(key: const ValueKey('blockedCollection.view'), title: context.l10n.settingsMuteBlockCollectionBlockedTitle, hint: context.l10n.settingsMuteBlockCollectionBlockedHint),
          const SizedBox(height: RasqSpacing.sm),
          OutlinedButton(
            key: const ValueKey('blockedCollection.unblock'),
            onPressed: () => ref.read(blockedCollectionsActionsProvider).unblock(entryKey),
            child: Text(context.l10n.settingsMuteBlockCollectionUnblock),
          ),
        ]),
      );
}

/// リスト / クリップの「…」(D-616): ブロック / ブロックを解除。ブロックしたら知らせて [onBlocked](画面を閉じるなど)。
Future<void> showBlockCollectionMenu(WidgetRef ref, BuildContext context, BlockedCollection entry, {VoidCallback? onBlocked}) async {
  final manager = ref.read(overlayManagerProvider);
  final blocked = ref.read(blockedCollectionKeysProvider).contains(entry.key);
  final box = context.findRenderObject() as RenderBox?;
  final anchor = box == null ? const Rect.fromLTWH(0, 80, 1, 1) : Rect.fromLTWH(box.size.width - 48, 56, 40, 40);
  final l10n = context.l10n;
  final pick = await manager.showDropdown<String>(id: 'blockedCollection.menu', anchor: anchor, items: [
    if (blocked) RasqDropdownItem(l10n.settingsMuteBlockCollectionUnblock, 'unblock') else RasqDropdownItem(l10n.settingsMuteBlockCollectionBlock, 'block', destructive: true),
  ]);
  if (pick == 'unblock') return ref.read(blockedCollectionsActionsProvider).unblock(entry.key);
  if (pick == 'block') await blockCollection(ref, entry, onBlocked: onBlocked);
}

/// ブロックして知らせる。
Future<void> blockCollection(WidgetRef ref, BlockedCollection entry, {VoidCallback? onBlocked}) async {
  final messenger = ref.read(rootMessengerKeyProvider).currentState;
  await ref.read(blockedCollectionsActionsProvider).block(entry);
  messenger?.showSnackBar(SnackBar(content: Text(appL10n.settingsMuteBlockCollectionBlockedSnack(entry.title))));
  onBlocked?.call();
}
