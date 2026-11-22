import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';
import 'package:rasq_store/rasq_store.dart';

import '../../app/providers.dart';
import '../../l10n/l10n.dart';

/// 投稿の行の投票 (D-645): その投稿が流れてきたアカウントの `SnsSession.vote` で送り、結果は [pollStateProvider] に置く。
/// [interactive] = false は見るだけ(共有の画像の見本)。
class PostPoll extends ConsumerStatefulWidget {
  const PostPoll({super.key, required this.post, this.interactive = true});
  final Post post;
  final bool interactive;

  @override
  ConsumerState<PostPoll> createState() => _PostPollState();
}

class _PostPollState extends ConsumerState<PostPoll> {
  var _sending = false;

  Future<void> _vote(SnsSession session, Set<int> choices) async {
    if (_sending) return;
    final key = widget.post.key;
    final store = ref.read(pollStateProvider.notifier);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l10n = context.l10n;
    setState(() => _sending = true);
    try {
      store.apply(key, await session.vote(widget.post.id, choices));
    } on UnsupportedError {
      messenger?.showSnackBar(SnackBar(content: Text(l10n.homePollUnsupported)));
    } catch (e) {
      debugPrint('vote failed: $e');
      messenger?.showSnackBar(SnackBar(content: Text(l10n.homePollVoteFailed)));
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
      onVote: session == null ? null : (choices) => _vote(session, choices),
    );
  }
}
