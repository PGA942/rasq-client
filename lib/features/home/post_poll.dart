import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';
import 'package:rasq_store/rasq_store.dart';

import '../../app/providers.dart';
import '../../l10n/l10n.dart';

/// 投稿 [post] の投票に [choices] を入れる (D-645)。その投稿が流れてきたアカウントの `SnsSession.vote` で送り、結果は
/// [pollStateProvider] に置く。投票の行と、選択肢のメディアの投票ボタン (D-888) が使う。
Future<void> sendPollVote(WidgetRef ref, BuildContext context, SnsSession session, Post post, Set<int> choices) async {
  final store = ref.read(pollStateProvider.notifier);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final l10n = context.l10n;
  try {
    store.apply(post.key, await session.vote(post.id, choices));
  } on UnsupportedError {
    messenger?.showSnackBar(SnackBar(content: Text(l10n.homePollUnsupported)));
  } catch (e) {
    debugPrint('vote failed: $e');
    messenger?.showSnackBar(SnackBar(content: Text(l10n.homePollVoteFailed)));
  }
}

/// 投稿の行の投票 (D-645): その投稿が流れてきたアカウントの `SnsSession.vote` で送り、結果は [pollStateProvider] に置く。
/// [interactive] = false は見るだけ(共有の画像の見本)。[optionDecorator] = 選択肢の行を包む(全画面の選択肢のメディア、D-888)。
class PostPoll extends ConsumerStatefulWidget {
  const PostPoll({super.key, required this.post, this.interactive = true, this.optionDecorator});
  final Post post;
  final bool interactive;
  final Widget Function(int index, Widget row)? optionDecorator;

  @override
  ConsumerState<PostPoll> createState() => _PostPollState();
}

class _PostPollState extends ConsumerState<PostPoll> {
  var _sending = false;

  Future<void> _vote(SnsSession session, Set<int> choices) async {
    if (_sending) return;
    setState(() => _sending = true);
    try {
      await sendPollVote(ref, context, session, widget.post, choices);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    final local = ref.watch(pollStateProvider.select((m) => m[post.key]));
    final session = widget.interactive ? ref.watch(sessionForAccountProvider(post.account.key)) : null;
    return RasqPollWidget(
      poll: effectivePoll(post.poll!, local),
      busy: _sending,
      allowPeek: widget.interactive,
      optionDecorator: widget.optionDecorator,
      onVote: session == null ? null : (choices) => _vote(session, choices),
    );
  }
}
