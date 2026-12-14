import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';

import '../../app/navigation.dart';
import '../../backend/rasq_account_page_api.dart';
import '../../l10n/l10n.dart';
import '../../shell/headers.dart';

/// RASQ アカウントのフォロー中 / フォロワー (D-929、Central S-159)。SNS の [FollowsScreen] と同じ 2 つのタブ。
/// 行を押すとその人の RASQ アカウントのページ。
class RasqFollowsScreen extends StatelessWidget {
  const RasqFollowsScreen({super.key, required this.handle, this.initialFollowers = false});
  final String handle;
  final bool initialFollowers;

  @override
  Widget build(BuildContext context) {
    final tabs = [RasqTabItem(context.l10n.usersFollowsTabFollowing), RasqTabItem(context.l10n.usersFollowsTabFollowers)];
    return DefaultTabController(
      length: 2,
      initialIndex: initialFollowers ? 1 : 0,
      child: Scaffold(
        key: const ValueKey('rasqFollows'),
        appBar: RasqPageHeader(title: '@$handle', bottom: RasqTabs(items: tabs)),
        body: TabBarView(children: [
          RasqFollowList(key: const ValueKey('rasqFollows.following'), handle: handle, followers: false),
          RasqFollowList(key: const ValueKey('rasqFollows.followers'), handle: handle, followers: true),
        ]),
      ),
    );
  }
}

/// 一覧。下まで来たら続き(50 件ずつ)。
class RasqFollowList extends ConsumerStatefulWidget {
  const RasqFollowList({super.key, required this.handle, required this.followers});
  final String handle;
  final bool followers;

  @override
  ConsumerState<RasqFollowList> createState() => _RasqFollowListState();
}

class _RasqFollowListState extends ConsumerState<RasqFollowList> with AutomaticKeepAliveClientMixin {
  static const _page = 50;
  final _items = <RasqFollowEntry>[];
  Object? _error;
  bool _loading = false;
  bool _done = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _more();
  }

  Future<void> _more() async {
    if (_loading || _done) return;
    final api = ref.read(rasqAccountPageApiProvider);
    if (api == null) {
      setState(() => _done = true);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final got = await api.followList(widget.handle, followers: widget.followers, before: _items.lastOrNull?.createdAt, limit: _page);
      if (!mounted) return;
      setState(() {
        _items.addAll(got);
        _done = got.length < _page || got.last.createdAt == null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = context.l10n;
    if (_items.isEmpty) {
      if (_error != null) {
        return RasqErrorView(code: ErrorCode.internalServerError.copyWith(message: '$_error'), onRetry: _more, retryLabel: l10n.usersReload);
      }
      if (_loading || !_done) return const RasqLoading();
      return RasqEmptyView(title: widget.followers ? l10n.usersFollowersEmpty : l10n.usersFollowingEmpty);
    }
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.extentAfter < 400) _more();
        return false;
      },
      child: ListView.builder(
        itemCount: _items.length + (_done ? 0 : 1),
        itemBuilder: (context, i) {
          if (i == _items.length) return const Padding(padding: EdgeInsets.all(RasqSpacing.md), child: RasqLoading());
          final e = _items[i];
          return RasqListTile(
            key: ValueKey('rasqFollows.row.${e.handle}'),
            leading: RasqAvatar(imageUrl: e.avatarUrl, size: RasqSizes.avatarMd, fallbackLabel: e.displayName.isEmpty ? e.handle : e.displayName),
            title: e.displayName.isEmpty ? '@${e.handle}' : e.displayName,
            subtitle: '@${e.handle}',
            onTap: () => context.pushRasqAccount(e.handle),
          );
        },
      ),
    );
  }
}
