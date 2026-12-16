import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_models/rasq_models.dart' as rasq show Page;
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import '../../session/session_providers.dart';
import '../../shell/headers.dart';
import '../post/open_link.dart';
import '../../l10n/l10n.dart';
import 'user_list.dart';
import 'user_providers.dart';

/// フォロー中 / フォロワー を表示 (tabs ∨フォロー中 / フォロワー).
class FollowsScreen extends ConsumerWidget {
  const FollowsScreen({super.key, required this.userId, this.initialFollowers = false, this.user, this.account});
  final String userId;
  final bool initialFollowers;
  final UserSummary? user;

  /// 一覧を引くアカウント(`AccountId.key`、D-469: ユーザーページを引いたアカウント)。null = [user] のアカウント(→ 無ければ現在)。
  final String? account;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tabs = [RasqTabItem(context.l10n.usersFollowsTabFollowing), RasqTabItem(context.l10n.usersFollowsTabFollowers)];
    final acct = account ?? user?.account.key;
    return DefaultTabController(
      length: 2,
      initialIndex: initialFollowers ? 1 : 0,
      child: Scaffold(
        appBar: RasqPageHeader(title: user?.displayName ?? context.l10n.usersFollowsTitle, bottom: RasqTabs(items: tabs)),
        body: TabBarView(children: [
          _List(k: (id: userId, followers: false, account: acct), user: user),
          _List(k: (id: userId, followers: true, account: acct), user: user),
        ]),
      ),
    );
  }
}

/// 別のサーバーの人(Mastodon / Misskey)の一覧の、本当の全部が見られるページ。見ているアカウントのサーバーと同じなら null。
/// 連合では、見ているサーバーは別のサーバーの人のフォロー / フォロワーのうち自分が知っている分しか返さない(ほとんど空)。
Uri? remoteFollowsPage(UserSummary user, {required String? viewerHost, required bool followers}) {
  if (user.account.kind != SnsKind.mastodon && user.account.kind != SnsKind.misskey) return null;
  final home = user.account.instance.toLowerCase();
  if (home.isEmpty || viewerHost == null || home == viewerHost.toLowerCase()) return null;
  final name = user.account.handle.split('@').first;
  if (name.isEmpty) return null;
  return Uri(scheme: 'https', host: home, pathSegments: ['@$name', followers ? 'followers' : 'following']);
}

class _List extends ConsumerWidget {
  const _List({required this.k, this.user});
  final ({String id, bool followers, String? account}) k;
  final UserSummary? user;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(followsProvider(k));
    final viewerHost = ref.watch(sessionForAccountProvider(k.account))?.account.instance;
    final remote = user == null ? null : remoteFollowsPage(user!, viewerHost: viewerHost, followers: k.followers);
    final list = _body(context, ref, page);
    if (remote == null) return list;
    // 別のサーバーの人 (D-936): 一覧はこのサーバーが知っている分だけ、と断って、その人のサーバーで全部を見るボタン。
    final scheme = Theme.of(context).colorScheme;
    return Column(children: [
      Container(
        key: const ValueKey('follows.remote'),
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        decoration: BoxDecoration(color: scheme.surfaceContainerHigh, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Expanded(child: Text(context.l10n.usersFollowsRemoteNote(remote.host), style: Theme.of(context).textTheme.bodySmall)),
          TextButton(
            key: const ValueKey('follows.remote.open'),
            onPressed: () => openLinkFromPost(context, remote),
            child: Text(context.l10n.usersFollowsRemoteOpen(remote.host)),
          ),
        ]),
      ),
      Expanded(child: list),
    ]);
  }

  Widget _body(BuildContext context, WidgetRef ref, AsyncValue<rasq.Page<UserSummary>> page) {
    return page.when(
      loading: () => const RasqLoading(),
      error: (e, _) => RasqErrorView(code: e is SnsApiException ? e.code : ErrorCode.internalServerError.copyWith(message: '$e'), onRetry: () => ref.invalidate(followsProvider(k)), retryLabel: context.l10n.usersReload),
      data: (p) => p.items.isEmpty ? RasqEmptyView(title: k.followers ? context.l10n.usersFollowersEmpty : context.l10n.usersFollowingEmpty) : UserList(users: p.items, account: k.account),
    );
  }
}
