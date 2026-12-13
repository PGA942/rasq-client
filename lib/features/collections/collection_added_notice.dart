import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart' hide RasqNotice;

import 'package:go_router/go_router.dart';

import '../../app/navigation.dart';
import '../../app/router.dart' show Routes;
import '../../backend/rasq_account_page_api.dart' show RasqNotice;
import '../../backend/rasq_collections_api.dart';
import '../../l10n/l10n.dart';
import 'collection_add_policy_screen.dart';
import 'rasq_collections.dart';

/// 「RASQ リスト / クリップに入れられました」の通知 (D-904、Central S-158)。
/// 押すとそのリスト / クリップ。下に「抜ける」「作った人をブロック」「入れてよい人」(自分の設定)。
class CollectionAddedNoticeTile extends ConsumerStatefulWidget {
  const CollectionAddedNoticeTile({super.key, required this.notice});
  final RasqNotice notice;

  @override
  ConsumerState<CollectionAddedNoticeTile> createState() => _CollectionAddedNoticeTileState();
}

class _CollectionAddedNoticeTileState extends ConsumerState<CollectionAddedNoticeTile> {
  bool _left = false;
  bool _blocked = false;

  @override
  Widget build(BuildContext context) {
    final n = widget.notice;
    final c = n.collection!;
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final isList = c.kind == RasqCollectionKind.list;
    final small = ButtonStyle(visualDensity: VisualDensity.compact, padding: WidgetStateProperty.all(const EdgeInsets.symmetric(horizontal: 10)));
    return InkWell(
      key: ValueKey('rasqNotice.${n.id}'),
      onTap: () => context.push(Routes.rasqCollection(c.code ?? c.id)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page, vertical: RasqSpacing.md),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Stack(clipBehavior: Clip.none, children: [
            RasqAvatar(imageUrl: c.owner.avatarUrl, size: RasqSizes.avatarSm, fallbackLabel: c.owner.displayName, onTap: () => context.pushRasqAccount(c.owner.handle)),
            Positioned(
              right: -4,
              bottom: -4,
              child: CircleAvatar(radius: 9, backgroundColor: scheme.surface, child: Icon(isList ? Icons.playlist_add : Icons.workspaces_outlined, size: 12, color: scheme.primary)),
            ),
          ]),
          const SizedBox(width: RasqSpacing.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(n.title, style: RasqTypography.bodySmall.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(n.body, style: RasqTypography.bodySmall.copyWith(color: scheme.onSurfaceVariant)),
              const SizedBox(height: RasqSpacing.xs),
              Wrap(spacing: RasqSpacing.xs, runSpacing: RasqSpacing.xs, children: [
                OutlinedButton(
                  key: ValueKey('rasqNotice.${n.id}.leave'),
                  style: small,
                  onPressed: _left
                      ? null
                      : () async {
                          if (await leaveRasqCollection(context, ref, c) && mounted) setState(() => _left = true);
                        },
                  child: Text(_left ? l10n.collectionsLeft : (isList ? l10n.collectionsMenuLeaveList : l10n.collectionsMenuLeaveClip)),
                ),
                OutlinedButton(
                  key: ValueKey('rasqNotice.${n.id}.block'),
                  style: small,
                  onPressed: _blocked
                      ? null
                      : () async {
                          if (await blockRasqCollectionOwner(context, ref, c.owner) && mounted) setState(() => _blocked = true);
                        },
                  child: Text(_blocked ? l10n.collectionsBlockedOwner(c.owner.displayName) : l10n.collectionsNoticeBlockOwner),
                ),
                TextButton(
                  key: ValueKey('rasqNotice.${n.id}.policy'),
                  style: small,
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const CollectionAddPolicyScreen())),
                  child: Text(l10n.collectionsAddPolicyTitle),
                ),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}
