import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_store/rasq_store.dart';

import '../../app/providers.dart';
import '../../l10n/l10n.dart';
import '../compose/poll_media/poll_media_io.dart';
import 'post_poll.dart';

/// 投票の選択肢のメディアの表示 (D-888)。
///
/// - タイムライン: 選択肢に紐づいた添付のタイルに、その選択肢の投票ボタンを重ねる([PollMediaVoteBadge])。タイルを押すと
///   ふだんどおり全画面。
/// - 全画面: 下側のアクションバーの FOW に投票の選択肢を入れ、選択肢の横にそのメディアの正方形を並べる。いま見ている
///   メディアの選択肢以外は薄く([PollMediaBallot])。FOW の折りたたみの段は選択肢が入るぶんまで広がる(上のブロックの実測)。

/// 添付 [mediaIndex] が選択肢に紐づいていれば、その選択肢の番号。
int? pollChoiceOfMedia(Map<int, int> assignment, int mediaIndex) {
  for (final e in assignment.entries) {
    if (e.value == mediaIndex) return e.key;
  }
  return null;
}

/// タイルに重ねる投票ボタン(紐づいていない添付には何も出さない)。投票前は「☐ 選択肢」、投票後 / 締め切り後は割合。
class PollMediaVoteBadge extends ConsumerStatefulWidget {
  const PollMediaVoteBadge({super.key, required this.post, required this.mediaIndex, this.interactive = true});
  final Post post;
  final int mediaIndex;
  final bool interactive;

  @override
  ConsumerState<PollMediaVoteBadge> createState() => _PollMediaVoteBadgeState();
}

class _PollMediaVoteBadgeState extends ConsumerState<PollMediaVoteBadge> {
  var _sending = false;

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    final fetched = post.poll;
    if (fetched == null) return const SizedBox.shrink();
    final choice = pollChoiceOfMedia(watchPollMediaAssignment(ref, post), widget.mediaIndex);
    if (choice == null) return const SizedBox.shrink();
    final poll = effectivePoll(fetched, ref.watch(pollStateProvider.select((m) => m[post.key])));
    if (choice >= poll.options.length) return const SizedBox.shrink();
    final option = poll.options[choice];
    final results = poll.showsResults(DateTime.now());
    final session = widget.interactive ? ref.watch(sessionForAccountProvider(post.account.key)) : null;
    final chosen = poll.votedIndices.contains(choice);
    final primary = Theme.of(context).colorScheme.primary;
    final percent = poll.totalVotes == 0 || poll.countsHidden ? null : (option.votes * 100 / poll.totalVotes).round();
    final label = results ? (percent == null ? option.text : '${option.text}  $percent%') : option.text;
    final onTap = results || session == null || _sending
        ? null
        : () async {
            setState(() => _sending = true);
            try {
              await sendPollVote(ref, context, session, post, {choice});
            } finally {
              if (mounted) setState(() => _sending = false);
            }
          };
    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Semantics(
          button: onTap != null,
          label: context.l10n.pollMediaVoteSemantics(option.text),
          child: Material(
            key: ValueKey('poll.media.vote.$choice'),
            color: chosen ? primary : Colors.black.withValues(alpha: 0.55),
            shape: StadiumBorder(side: BorderSide(color: chosen ? primary : Colors.white.withValues(alpha: 0.8))),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(chosen ? Icons.check_circle : (results ? Icons.bar_chart : Icons.how_to_vote_outlined), size: 16, color: RasqColors.white),
                  const SizedBox(width: 4),
                  Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: RasqColors.white, fontSize: 12, fontWeight: FontWeight.w600))),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 全画面の FOW に入れる投票: 選択肢の横にメディアの正方形、いまの選択肢([currentMedia] の選択肢)以外は薄く。
/// 選択肢にメディアが 1 つも紐づいていなければ何も出さない。
class PollMediaBallot extends ConsumerWidget {
  const PollMediaBallot({super.key, required this.post, required this.currentMedia});
  final Post post;
  final int currentMedia;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final assignment = watchPollMediaAssignment(ref, post);
    if (post.poll == null || assignment.isEmpty) return const SizedBox.shrink();
    final current = pollChoiceOfMedia(assignment, currentMedia);
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      key: const ValueKey('viewer.poll.media'),
      padding: const EdgeInsets.symmetric(vertical: RasqSpacing.xs),
      child: PostPoll(
        post: post,
        optionDecorator: (i, row) {
          final mi = assignment[i];
          final m = mi == null || mi >= post.media.length ? null : post.media[mi];
          final dim = current != null && i != current;
          return AnimatedOpacity(
            key: ValueKey('viewer.poll.option.$i'),
            duration: const Duration(milliseconds: 180),
            opacity: dim ? 0.35 : 1,
            child: Row(children: [
              SizedBox.square(
                dimension: 40,
                child: m == null
                    ? const SizedBox.shrink()
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: switch (m.type) {
                          MediaType.image || MediaType.gif || MediaType.video => Image(image: rasqMediaImage(context, m.thumbnailUrl ?? m.url, decodeWidth: 96), fit: BoxFit.cover, errorBuilder: (_, _, _) => ColoredBox(color: scheme.surfaceContainerHighest)),
                          MediaType.file => ColoredBox(color: scheme.surfaceContainerHighest, child: Icon(Icons.insert_drive_file_outlined, size: 20, color: scheme.onSurfaceVariant)),
                        },
                      ),
              ),
              const SizedBox(width: RasqSpacing.sm),
              Expanded(child: row),
            ]),
          );
        },
      ),
    );
  }
}
