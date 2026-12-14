import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';

import '../../l10n/l10n.dart';
import '../../text/inline_spans.dart';
import '../child_safe/child_safe_providers.dart' show childGateProvider;
import 'dm_layout.dart';
import 'dm_message_list.dart' show dmThreadRootProvider;

/// [posts] を流れに分ける (D-910 / D-913)。親を読み込んでいない返信は、サーバーから引いたスレッドの根で同じ流れにまとめる。
/// DM の部屋の並び([DmMessageList])と、流れの一覧([DmThreadList]、D-926)で同じものを使う。
List<DmBranch> watchDmBranches(WidgetRef ref, List<Post> posts, {bool newestBottom = false}) {
  final split = posts.isNotEmpty && dmSplitsByBranch(posts.first.account.kind);
  final roots = <String, Post>{
    if (split)
      for (final p in dmOrphanReplies(posts))
        p.id: ?ref.watch(dmThreadRootProvider((account: p.account.key, id: p.id))).value,
  };
  return dmBranches(posts, split: split, newestBottom: newestBottom, roots: roots);
}

/// 流れの見出し (D-913): 大元の投稿の書き出し。空なら null。
String? dmBranchHead(DmBranch b) {
  final first = b.root ?? b.messages.first;
  final head = first.body.replaceAll(RegExp(r'\s+'), ' ').trim();
  return head.isEmpty ? null : head;
}

/// 流れの一覧を先に出すか (D-926): Fediverse(Misskey / Mastodon)の 1 対 1 の DM だけ。Bluesky / mixi2 の DM やチャットは 1 本の会話。
bool dmShowsThreadList(DmRoom? room, SnsKind? kind) => room?.kind != DmRoomKind.chat && kind != null && dmSplitsByBranch(kind);

/// 人の DM へ移るときの、ひと区切りの画面 (D-926、ユーザーのスケッチ 2026-12-14)。
///
/// 上 = 相手(アイコン・名前・@ハンドル)、その下に新着の数(赤)、その下に流れ(スレッド)ごとの行:
/// 最後に書いた人のアイコン / 流れの見出し(太字)/ 最後のメッセージ(灰色、2 行まで)/ ›。自分が始めた流れも並ぶ。
/// 行を押すとその流れだけの画面へ。
class DmThreadList extends ConsumerWidget {
  const DmThreadList({super.key, required this.peer, required this.branches, required this.unread, required this.onOpen, this.controller});
  final UserSummary peer;
  final List<DmBranch> branches;
  final int unread;
  final ValueChanged<DmBranch> onOpen;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final gate = ref.watch(childGateProvider);
    return ListView(
      key: const ValueKey('dm.threads'),
      controller: controller,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 120),
      children: [
        Container(
          key: const ValueKey('dm.threads.peer'),
          margin: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.md, RasqSpacing.page, 0),
          padding: const EdgeInsets.all(RasqSpacing.md),
          decoration: BoxDecoration(border: Border.all(color: scheme.outlineVariant), borderRadius: BorderRadius.circular(RasqSizes.radiusMd)),
          child: Row(children: [
            RasqAvatar(imageUrl: peer.avatarUrl, size: RasqSizes.avatarLg, presence: peer.presence, fallbackLabel: peer.displayName),
            const SizedBox(width: RasqSpacing.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(peer.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: RasqTypography.title),
                Text('@${peer.handle}', maxLines: 1, overflow: TextOverflow.ellipsis, style: RasqTypography.caption.copyWith(color: scheme.primary)),
              ]),
            ),
          ]),
        ),
        if (unread > 0)
          Padding(
            key: const ValueKey('dm.threads.unread'),
            padding: const EdgeInsets.only(top: RasqSpacing.md),
            child: Center(child: Text(context.l10n.dmThreadsUnread(unread), style: RasqTypography.title.copyWith(color: RasqColors.danger, fontWeight: FontWeight.w800))),
          ),
        const SizedBox(height: RasqSpacing.sm),
        if (branches.isEmpty) RasqEmptyView(title: context.l10n.dmRoomEmpty),
        for (final b in branches)
          _ThreadRow(
            key: ValueKey('dm.threads.row.${b.key}'),
            branch: b,
            hidden: gate.postHidden(b.latest),
            onTap: () => onOpen(b),
          ),
      ],
    );
  }
}

class _ThreadRow extends StatelessWidget {
  const _ThreadRow({super.key, required this.branch, required this.hidden, required this.onTap});
  final DmBranch branch;
  final bool hidden;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final last = branch.latest;
    final head = dmBranchHead(branch);
    final preview = last.body.isEmpty ? (last.media.isNotEmpty ? context.l10n.dmMediaPlaceholder : '') : last.body;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page, vertical: RasqSpacing.md),
        child: Row(children: [
          RasqAvatar(imageUrl: last.author.avatarUrl, size: RasqSizes.avatarLg, presence: last.author.presence, fallbackLabel: last.author.displayName),
          const SizedBox(width: RasqSpacing.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                Expanded(
                  child: Text(
                    hidden ? context.l10n.dmLastMessageHidden : head ?? context.l10n.dmBranchUntitled,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: RasqTypography.body.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: RasqSpacing.sm),
                Text(context.l10n.dmBranchCount(branch.messages.length), style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
              ]),
              const SizedBox(height: 2),
              // 1 通だけの流れなど、見出しと同じ文なら繰り返さない。
              if (!hidden && preview.replaceAll(RegExp(r'\s+'), ' ').trim() != head)
                RasqRichText(
                  InlineSpans.parse(preview),
                  style: RasqTypography.bodySmall.copyWith(color: scheme.onSurfaceVariant),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
            ]),
          ),
          const SizedBox(width: RasqSpacing.sm),
          Icon(Icons.chevron_right, color: scheme.onSurface),
        ]),
      ),
    );
  }
}
