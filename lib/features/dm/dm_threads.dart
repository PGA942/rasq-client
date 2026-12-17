import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';

import '../../l10n/l10n.dart';
import '../../text/inline_spans.dart';
import '../child_safe/child_safe_providers.dart' show childGateProvider;
import '../servers/server_badge.dart' show ServerIcon;
import '../relational/relational_engine.dart' show extractFeatures, strongAnchors;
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

/// 相手との DM で話題になっている語 (D-926、ユーザー指定 2026-12-14「関連TLと同様に話題になっている固有名詞」)。
/// 関連TLの特徴語([extractFeatures]: #タグ・カタカナ / 英数の語・漢字の連なり)を数え、ハッシュタグを先に、2 通以上に出てくる語を
/// 多い順に。URL・数字だけ・@ハンドル(メンション)・参加者の名前は除く。最大 [max] 個。
List<String> dmTopicTags(List<Post> posts, {int max = 3}) {
  final people = <String>{for (final p in posts) ...[p.author.handle.toLowerCase(), p.author.displayName.toLowerCase()]};
  final counts = <String, int>{};
  final tags = <String, int>{};
  for (final p in posts) {
    for (final a in strongAnchors(p)) {
      tags[a.substring(1)] = (tags[a.substring(1)] ?? 0) + 1;
    }
    final mentions = {for (final m in RegExp(r'@([A-Za-z0-9_.-]+)').allMatches(p.body)) m.group(1)!.toLowerCase()};
    for (final f in extractFeatures(p)) {
      if (f.length < 2 || mentions.contains(f) || people.contains(f) || RegExp(r'^[0-9._-]+$').hasMatch(f) || f.startsWith('http') || f.contains('.') || f.contains('/')) continue;
      counts[f] = (counts[f] ?? 0) + 1;
    }
  }
  final out = <String>[];
  for (final e in (tags.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))) {
    if (out.length < max) out.add(e.key);
  }
  final frequent = counts.entries.where((e) => e.value >= 2 && !out.contains(e.key)).toList()..sort((a, b) => b.value != a.value ? b.value.compareTo(a.value) : b.key.length.compareTo(a.key.length));
  for (final e in frequent) {
    if (out.length >= max) break;
    out.add(e.key);
  }
  return out;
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
  const DmThreadList({super.key, required this.peer, required this.branches, required this.unread, required this.onOpen, this.controller, this.tags = const [], this.onTag});
  final UserSummary peer;

  /// 話題になっている語 ([dmTopicTags])。相手の名前の右に出す。押すと [onTag]。
  final List<String> tags;
  final ValueChanged<String>? onTag;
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
            // 右下にその人のサーバーのアイコン(スケッチの点、検索の最近の人と同じ置き方)。
            Stack(clipBehavior: Clip.none, children: [
              RasqAvatar(imageUrl: peer.avatarUrl, size: RasqSizes.avatarLg, presence: peer.presence, fallbackLabel: peer.displayName),
              Positioned(
                right: -2,
                bottom: -2,
                child: DecoratedBox(
                  key: const ValueKey('dm.threads.peer.server'),
                  decoration: BoxDecoration(color: scheme.surface, borderRadius: BorderRadius.circular(5), border: Border.all(color: scheme.surface, width: 1.5)),
                  child: ServerIcon(account: peer.account, size: 18),
                ),
              ),
            ]),
            const SizedBox(width: RasqSpacing.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(peer.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: RasqTypography.title),
                Text('@${peer.handle}', maxLines: 1, overflow: TextOverflow.ellipsis, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
              ]),
            ),
            if (tags.isNotEmpty) ...[
              const SizedBox(width: RasqSpacing.sm),
              Flexible(
                child: Wrap(
                  key: const ValueKey('dm.threads.tags'),
                  alignment: WrapAlignment.end,
                  spacing: RasqSpacing.sm,
                  children: [
                    for (final t in tags)
                      InkWell(
                        key: ValueKey('dm.threads.tag.$t'),
                        onTap: onTag == null ? null : () => onTag!(t),
                        child: Text('#$t', maxLines: 1, overflow: TextOverflow.ellipsis, style: RasqTypography.body.copyWith(color: scheme.primary, fontWeight: FontWeight.w700)),
                      ),
                  ],
                ),
              ),
            ],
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

/// 流れ 1 本の角丸の枠 (D-958、ユーザー指定 2026-12-17「角丸の › のタイルは中に 1〜3 投稿をまとめて入れる」):
/// 見出し(大元の書き出し・件数・›)と、その流れの新しいほうの [dmThreadPreviewMax] 通(古い順。アイコン・名前・時刻・本文 2 行)。
/// 押すとその流れだけの画面へ。
const dmThreadPreviewMax = 3;

class _ThreadRow extends ConsumerWidget {
  const _ThreadRow({super.key, required this.branch, required this.hidden, required this.onTap});
  final DmBranch branch;
  final bool hidden;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final gate = ref.watch(childGateProvider);
    final head = dmBranchHead(branch);
    final msgs = branch.messages;
    final shown = msgs.sublist(msgs.length > dmThreadPreviewMax ? msgs.length - dmThreadPreviewMax : 0);
    // 大元を中に出しているなら、見出しに同じ文を繰り返さない(1 通だけの流れなど)。
    final rootShown = shown.first.id == (branch.root ?? msgs.first).id;
    final radius = BorderRadius.circular(RasqSizes.radiusMd);
    return Padding(
      padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.xs, RasqSpacing.page, RasqSpacing.xs),
      child: Material(
        color: scheme.surface,
        shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: scheme.outlineVariant)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(RasqSpacing.md, RasqSpacing.sm, RasqSpacing.xs, RasqSpacing.sm),
            child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Row(children: [
                    Icon(Icons.forum_outlined, size: 14, color: scheme.onSurfaceVariant),
                    const SizedBox(width: 4),
                    Expanded(
                      child: rootShown
                          ? const SizedBox.shrink()
                          : Text(
                              hidden ? context.l10n.dmLastMessageHidden : head ?? context.l10n.dmBranchUntitled,
                              key: const ValueKey('dm.threads.head'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: RasqTypography.body.copyWith(fontWeight: FontWeight.w700),
                            ),
                    ),
                    const SizedBox(width: RasqSpacing.sm),
                    Text(context.l10n.dmBranchCount(msgs.length), style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
                  ]),
                  if (msgs.length > shown.length)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text('⋯', style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
                    ),
                  for (final p in shown)
                    _ThreadMessage(key: ValueKey('dm.threads.msg.${p.key}'), post: p, hidden: gate.postHidden(p)),
                ]),
              ),
              const SizedBox(width: RasqSpacing.xs),
              Icon(Icons.chevron_right, color: scheme.onSurface),
            ]),
          ),
        ),
      ),
    );
  }
}

/// 枠の中の 1 通(小さいアイコン・名前・時刻・本文 2 行)。
class _ThreadMessage extends StatelessWidget {
  const _ThreadMessage({super.key, required this.post, required this.hidden});
  final Post post;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final p = post;
    final text = p.body.isEmpty ? (p.media.isNotEmpty ? context.l10n.dmMediaPlaceholder : '') : p.body;
    final muted = RasqTypography.bodySmall.copyWith(color: scheme.onSurfaceVariant);
    return Padding(
      padding: const EdgeInsets.only(top: RasqSpacing.sm),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        RasqAvatar(imageUrl: p.author.avatarUrl, size: 28, fallbackLabel: p.author.displayName),
        const SizedBox(width: RasqSpacing.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Flexible(child: Text(p.author.displayName.isEmpty ? p.author.handle : p.author.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: RasqTypography.caption.copyWith(fontWeight: FontWeight.w700))),
              const SizedBox(width: RasqSpacing.xs),
              RasqTimestamp(p.createdAt),
            ]),
            if (hidden)
              Text(context.l10n.dmLastMessageHidden, maxLines: 1, overflow: TextOverflow.ellipsis, style: muted.copyWith(fontStyle: FontStyle.italic))
            else if (text.isNotEmpty)
              RasqRichText(InlineSpans.parse(text), style: RasqTypography.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
          ]),
        ),
      ]),
    );
  }
}
