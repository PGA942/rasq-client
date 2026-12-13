import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import '../../app/navigation.dart';
import '../../l10n/l10n.dart';
import '../home/post_row.dart';
import 'dm_layout.dart';

/// DM のメッセージの並び (D-910): Discord のような表示。
///
/// - 同じ人が 1 分以内に続けて送ったメッセージは、アイコンと名前を省いて詰める(返信には使わない)。
/// - アイコンの下(続きのメッセージはアイコンの場所)に、リアクションと … だけの DM のアクションバー。長押しで、もともとのアクションバー。
/// - Fediverse(Misskey / Mastodon)の DM は、元の流れ(返信の根)ごとに枠で分ける。
/// - [newestBottom] = 新しいメッセージを下に(開くといちばん下)。
class DmMessageList extends ConsumerWidget {
  const DmMessageList({super.key, required this.posts, required this.actions, required this.onAction, this.newestBottom = false});
  final List<Post> posts;
  final List<ActionDescriptor> actions;
  final Future<void> Function(Post, ActionDescriptor, {Map<String, Object?> args}) onAction;
  final bool newestBottom;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final split = posts.isNotEmpty && dmSplitsByBranch(posts.first.account.kind);
    final branches = dmBranches(posts, split: split);
    final tiled = branches.length > 1;
    return ListView.builder(
      key: const ValueKey('dm.messages'),
      physics: const AlwaysScrollableScrollPhysics(),
      // 並びは新しい順。新しいものを下にするときは、ListView を逆にする(開いたときいちばん下)。
      reverse: newestBottom,
      padding: const EdgeInsets.symmetric(vertical: RasqSpacing.sm),
      itemCount: branches.length,
      itemBuilder: (context, i) {
        final b = branches[i];
        final column = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: _messages(context, b.messages));
        if (!tiled) return column;
        return _BranchTile(key: ValueKey('dm.branch.${b.key}'), branch: b, child: column);
      },
    );
  }

  /// 1 本の流れのメッセージ(古い順の [chrono])を、表示の順に。
  List<Widget> _messages(BuildContext context, List<Post> chrono) {
    final n = chrono.length;
    final cont = [for (var i = 0; i < n; i++) dmContinues(i == 0 ? null : chrono[i - 1], chrono[i])];
    final out = <Widget>[];
    // 新しいのが上のときは、続きのまとまりのいちばん新しいメッセージに名前を出す(上から読むので)。
    final order = newestBottom ? [for (var i = 0; i < n; i++) i] : [for (var i = n - 1; i >= 0; i--) i];
    for (final i in order) {
      final p = chrono[i];
      final continued = newestBottom ? cont[i] : (i + 1 < n && cont[i + 1]);
      final prev = i == 0 ? null : chrono[i - 1];
      final parent = p.replyToId ?? p.replyTo?.id;
      if (!continued && out.isNotEmpty) out.add(const SizedBox(height: RasqSpacing.xs));
      out.add(PostRow(
        key: ValueKey('dm.row.${p.key}'),
        post: p,
        actions: actions,
        onAction: (a, {args = const {}}) => onAction(p, a, args: args),
        onTap: () => context.pushPost(p),
        dense: true,
        dm: PostDmLayout(continued: continued),
        // すぐ前のメッセージへの返信は、元を出さない(流れの続き)。
        showReplyParent: parent != null && parent != prev?.id,
      ));
    }
    return out;
  }
}

/// 元の流れの枠 (D-910): 最初のメッセージの書き出しと件数を見出しに。
class _BranchTile extends StatelessWidget {
  const _BranchTile({super.key, required this.branch, required this.child});
  final DmBranch branch;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final first = branch.messages.first;
    final head = first.body.replaceAll(RegExp(r'\s+'), ' ').trim();
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: RasqSpacing.sm, vertical: RasqSpacing.xs),
      decoration: BoxDecoration(border: Border.all(color: scheme.outlineVariant), borderRadius: BorderRadius.circular(RasqSizes.radiusMd)),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(RasqSpacing.md, RasqSpacing.sm, RasqSpacing.md, RasqSpacing.xs),
          child: Row(children: [
            Icon(Icons.forum_outlined, size: 14, color: scheme.onSurfaceVariant),
            const SizedBox(width: 4),
            Expanded(child: Text(head.isEmpty ? context.l10n.dmBranchUntitled : head, maxLines: 1, overflow: TextOverflow.ellipsis, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant))),
            const SizedBox(width: RasqSpacing.sm),
            Text(context.l10n.dmBranchCount(branch.messages.length), style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
          ]),
        ),
        child,
      ]),
    );
  }
}
