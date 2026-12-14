import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import '../../app/navigation.dart';
import '../../l10n/l10n.dart';
import '../../app/providers.dart';
import '../home/post_row.dart';
import 'dm_layout.dart';
import 'dm_threads.dart' show watchDmBranches;

/// DM のメッセージの並び (D-910): Discord のような表示。
///
/// - 同じ人が 1 分以内に続けて送ったメッセージは、アイコンと名前を省いて詰める(返信には使わない)。
/// - アイコンの下(続きのメッセージはアイコンの場所)に、リアクションと … だけの DM のアクションバー。長押しで、もともとのアクションバー。
/// - Fediverse(Misskey / Mastodon)の DM は、元の流れ(返信の根)ごとに枠で分ける。
/// - [newestBottom] = 新しいメッセージを下に(開くといちばん下)。
/// 返信の大元 (D-913): 親を読み込んでいない返信のスレッドを引いて、いちばん古い祖先を返す(引けなければ null)。
/// 一度引けたものは画面を閉じても覚えておく(同じ DM を開き直すたびに引かない)。
final dmThreadRootProvider = FutureProvider.autoDispose.family<Post?, ({String account, String id})>((ref, k) async {
  final s = ref.watch(sessionForAccountProvider(k.account));
  if (s == null) return null;
  try {
    final t = await s.thread(k.id);
    ref.keepAlive();
    return t.ancestors.firstOrNull;
  } catch (_) {
    return null;
  }
});

class DmMessageList extends ConsumerStatefulWidget {
  const DmMessageList({super.key, required this.posts, required this.actions, required this.onAction, this.newestBottom = false, this.branchKey, this.controller});
  final List<Post> posts;

  /// この流れだけを出す (D-926、流れの一覧から開いたとき)。たたまない。
  final String? branchKey;
  final ScrollController? controller;
  final List<ActionDescriptor> actions;
  final Future<void> Function(Post, ActionDescriptor, {Map<String, Object?> args}) onAction;
  final bool newestBottom;

  @override
  ConsumerState<DmMessageList> createState() => _DmMessageListState();
}

class _DmMessageListState extends ConsumerState<DmMessageList> {
  /// 開いた枠(前のメッセージも出す、D-913)。
  final _open = <String>{};

  /// 開いた時点でいちばん長い流れ (D-926): たたまずに出す。あとから伸びた流れには替えない(表示が跳ねないように)。
  bool _longestPicked = false;

  List<Post> get posts => widget.posts;
  List<ActionDescriptor> get actions => widget.actions;
  bool get newestBottom => widget.newestBottom;

  @override
  Widget build(BuildContext context) {
    // 大元のツリー (D-913): 親を読み込んでいない返信は、サーバーからスレッドの根を引いて同じ根の流れを 1 つの枠にまとめる。
    var branches = watchDmBranches(ref, posts);
    final only = widget.branchKey;
    if (only != null) {
      branches = [for (final b in branches) if (b.key == only) b];
      _open.add(only);
    }
    if (!_longestPicked && branches.length > 1) {
      _longestPicked = true;
      final longest = branches.reduce((a, b) => b.messages.length > a.messages.length ? b : a);
      _open.add(longest.key);
    }
    final tiled = branches.length > 1 || only != null;
    return ListView.builder(
      key: const ValueKey('dm.messages'),
      controller: widget.controller,
      physics: const AlwaysScrollableScrollPhysics(),
      // 並びは新しい順。新しいものを下にするときは、ListView を逆にする(開いたときいちばん下)。
      reverse: newestBottom,
      padding: const EdgeInsets.symmetric(vertical: RasqSpacing.sm),
      itemCount: branches.length,
      itemBuilder: (context, i) {
        final b = branches[i];
        if (!tiled) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: _messages(context, b.messages));
        // 長い枠は、新しいほうの数件だけ出して「前の n 件」で開く (D-913)。
        final open = _open.contains(b.key) || b.messages.length <= dmBranchCollapseOver;
        final shown = open ? b.messages : b.messages.sublist(b.messages.length - dmBranchShown);
        final hidden = b.messages.length - shown.length;
        final more = hidden == 0
            ? null
            : TextButton.icon(
                key: ValueKey('dm.branch.more.${b.key}'),
                onPressed: () => setState(() => _open.add(b.key)),
                icon: const Icon(Icons.unfold_more, size: 18),
                label: Text(context.l10n.dmBranchShowEarlier(hidden)),
              );
        final msgs = _messages(context, shown, inTile: b.messages);
        // 前のメッセージの側(古いほう)に「前の n 件」。
        final column = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          if (more != null && newestBottom) Align(alignment: Alignment.centerLeft, child: more),
          ...msgs,
          if (more != null && !newestBottom) Align(alignment: Alignment.centerLeft, child: more),
        ]);
        return _BranchTile(key: ValueKey('dm.branch.${b.key}'), branch: b, child: column);
      },
    );
  }

  /// 1 本の流れのメッセージ(古い順の [chrono])を、表示の順に。
  List<Widget> _messages(BuildContext context, List<Post> chrono, {List<Post> inTile = const []}) {
    final tileIds = {for (final p in inTile) p.id};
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
        onAction: (a, {args = const {}}) => widget.onAction(p, a, args: args),
        onTap: () => context.pushPost(p),
        dm: PostDmLayout(continued: continued),
        // すぐ前のメッセージへの返信は、元を出さない(流れの続き)。同じ枠の中への返信も出さない(枠の見出しが大元)。
        showReplyParent: parent != null && parent != prev?.id && !tileIds.contains(parent),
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
    // 見出し = 大元の投稿の書き出し(読み込んでいなければサーバーから引いたもの)(D-913)。
    final first = branch.root ?? branch.messages.first;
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
