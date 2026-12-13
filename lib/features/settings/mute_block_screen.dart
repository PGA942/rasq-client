import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../l10n/l10n.dart';
import '../../shell/headers.dart';
import '../users/user_providers.dart';
import '../notifications/notification_mute.dart';
import 'blocked_collections.dart';
import 'blocked_words.dart';
import '../collections/collection_add_policy_screen.dart';
import '../collections/rasq_collections.dart' show hasRasqAccountProvider;

/// ミュート/ブロック一覧: tabs ∨ブロック / ミュート. ∨ → ブロックしたユーザー/ワード/リスト.
class MuteBlockScreen extends ConsumerStatefulWidget {
  const MuteBlockScreen({super.key, this.notifications = false});

  /// ミュートのタブの「通知のミュート」で開く (D-725、通知の「…」から)。
  final bool notifications;
  @override
  ConsumerState<MuteBlockScreen> createState() => _MuteBlockScreenState();
}

class _MuteBlockScreenState extends ConsumerState<MuteBlockScreen> {
  String _blockKind = 'users';
  late String _muteKind = widget.notifications ? 'notifications' : 'users';

  @override
  Widget build(BuildContext context) {
    final manager = ref.watch(overlayManagerProvider);
    final l = context.l10n;
    final tabs = [RasqTabItem(l.settingsMuteBlockBlockTab), RasqTabItem(l.settingsMuteBlockMuteTab)];
    return DefaultTabController(
      length: 2,
      initialIndex: widget.notifications ? 1 : 0,
      child: Scaffold(
        appBar: RasqPageHeader(
          title: l.settingsMuteBlockTitle,
          bottom: RasqTabs(
            items: tabs,
            mode: RasqTabsMode.fixed,
            onSelectedTabTap: (i, rect) async {
              if (i == 1) {
                // ミュート: SNS のミュート / 通知のミュート (D-725)。
                final pick = await manager.showDropdown<String>(id: 'mute.kind', anchor: rect, dense: true, items: [
                  RasqDropdownItem(l.settingsMuteBlockMutedUsers, 'users', checked: _muteKind == 'users'),
                  RasqDropdownItem(l.settingsMuteBlockNotifMute, 'notifications', checked: _muteKind == 'notifications'),
                ]);
                if (pick != null) setState(() => _muteKind = pick);
                return;
              }
              final pick = await manager.showDropdown<String>(id: 'block.kind', anchor: rect, dense: true, items: [
                RasqDropdownItem(l.settingsMuteBlockBlockedUsers, 'users', checked: _blockKind == 'users'),
                RasqDropdownItem(l.settingsMuteBlockBlockedWords, 'words', checked: _blockKind == 'words'),
                RasqDropdownItem(l.settingsMuteBlockBlockedLists, 'lists', checked: _blockKind == 'lists'),
              ]);
              if (pick != null) setState(() => _blockKind = pick);
            },
          ),
        ),
        body: TabBarView(children: [
          // ブロックしたワード (D-615) / リスト・クリップ (D-616)。
          switch (_blockKind) { 'words' => const BlockedWordsView(), 'lists' => const BlockedCollectionsView(), _ => const _Users(blocked: true) },
          _muteKind == 'notifications' ? const NotificationMuteView() : const _Users(blocked: false),
        ]),
      ),
    );
  }
}

class _Users extends ConsumerWidget {
  const _Users({required this.blocked});
  final bool blocked;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = blocked ? ref.watch(blockedUsersProvider) : ref.watch(mutedUsersProvider);
    final s = ref.watch(currentSnsSessionProvider);
    final tokens = RasqTokens.of(context);
    final l = context.l10n;
    Future<void> undo(UserSummary u) async {
      if (s == null) return;
      blocked ? await s.setBlocked(u.id, false) : await s.setMuted(u.id, false);
      ref.invalidate(blocked ? blockedUsersProvider : mutedUsersProvider);
    }

    return page.when(
      loading: () => const RasqLoading(),
      error: (e, _) => RasqErrorView(code: e is SnsApiException ? e.code : ErrorCode.internalServerError.copyWith(message: '$e'), onRetry: () => ref.invalidate(blocked ? blockedUsersProvider : mutedUsersProvider), retryLabel: l.settingsMuteBlockRetryButton),
      data: (p) => p.items.isEmpty
          ? RasqEmptyView(title: blocked ? l.settingsMuteBlockNoBlockedUsers : l.settingsMuteBlockNoMutedUsers)
          : ListView.separated(
              itemCount: p.items.length,
              separatorBuilder: (_, _) => const Divider(),
              itemBuilder: (context, i) => RasqUserRow(
                user: p.items[i],
                onTap: () => context.pushUser(p.items[i]),
                trailing: RasqTogglePillButton(label: blocked ? l.settingsMuteBlockBlockButton : l.settingsMuteBlockMuteButton, activeLabel: blocked ? l.settingsMuteBlockBlockingButton : l.settingsMuteBlockMutingButton, active: true, activeColor: blocked ? tokens.danger : null, onPressed: () => undo(p.items[i])),
                onMore: () {},
              ),
            ),
    );
  }
}

/// ブロックしたワード (D-615): 足す欄・一覧(外す)・SNS への反映のスイッチ・SNS から取り込む。
class BlockedWordsView extends ConsumerStatefulWidget {
  const BlockedWordsView({super.key});
  @override
  ConsumerState<BlockedWordsView> createState() => _BlockedWordsViewState();
}

class _BlockedWordsViewState extends ConsumerState<BlockedWordsView> {
  final _input = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _run(Future<BlockedWordsSyncResult?> Function() op) async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l = context.l10n;
    try {
      final r = await op();
      if (r != null && r.failures.isNotEmpty) messenger?.showSnackBar(SnackBar(content: Text(l.settingsMuteBlockWordsSyncFailed(r.failures.keys.join(', ')))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _add() {
    final w = _input.text.trim();
    if (w.isEmpty) return;
    _input.clear();
    _run(() => ref.read(blockedWordsActionsProvider).add(w));
  }

  Future<void> _import() async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l = context.l10n;
    try {
      final r = await ref.read(blockedWordsActionsProvider).importFromSns();
      messenger?.showSnackBar(SnackBar(content: Text(r.failures.isEmpty ? l.settingsMuteBlockWordsImported(r.added) : l.settingsMuteBlockWordsSyncFailed(r.failures.keys.join(', ')))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final words = ref.watch(blockedWordsProvider);
    final sync = ref.watch(blockedWordsSyncProvider);
    return ListView(key: const ValueKey('blockedWords'), children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.md, RasqSpacing.sm, 0),
        child: Row(children: [
          Expanded(
            child: TextField(
              key: const ValueKey('blockedWords.input'),
              controller: _input,
              enabled: !_busy,
              onSubmitted: (_) => _add(),
              decoration: InputDecoration(hintText: l.settingsMuteBlockWordsHint, isDense: true),
            ),
          ),
          TextButton(key: const ValueKey('blockedWords.add'), onPressed: _busy ? null : _add, child: Text(l.settingsMuteBlockWordsAdd)),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.xs, RasqSpacing.page, RasqSpacing.sm),
        child: Text(l.settingsMuteBlockWordsNote, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
      ),
      RasqSwitchListTile(
        key: const ValueKey('blockedWords.sync'),
        title: l.settingsMuteBlockWordsSyncTitle,
        subtitle: l.settingsMuteBlockWordsSyncSubtitle,
        value: sync,
        onChanged: (v) => ref.read(blockedWordsActionsProvider).setSync(v),
      ),
      RasqListTile(key: const ValueKey('blockedWords.import'), title: l.settingsMuteBlockWordsImport, leading: const Icon(Icons.download_outlined), chevron: false, onTap: _busy ? null : _import),
      RasqSectionHeader(title: l.settingsMuteBlockBlockedWords),
      if (words.isEmpty)
        Padding(padding: const EdgeInsets.all(RasqSpacing.page), child: RasqEmptyView(title: l.settingsMuteBlockWordsEmpty))
      else
        for (final w in words)
          RasqListTile(
            key: ValueKey('blockedWords.row.$w'),
            title: w,
            chevron: false,
            trailing: RasqIconButton(key: ValueKey('blockedWords.remove.$w'), icon: Icons.close, size: 18, tooltip: l.settingsMuteBlockWordsRemove, onPressed: _busy ? null : () => _run(() => ref.read(blockedWordsActionsProvider).remove(w))),
          ),
    ]);
  }
}

/// 通知のミュート (D-725): 言葉を足す欄・言葉の一覧・ミュートした人の一覧(端末だけ、SNS には送らない)。
class NotificationMuteView extends ConsumerStatefulWidget {
  const NotificationMuteView({super.key});
  @override
  ConsumerState<NotificationMuteView> createState() => _NotificationMuteViewState();
}

class _NotificationMuteViewState extends ConsumerState<NotificationMuteView> {
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _add() {
    final w = _input.text.trim();
    if (w.isEmpty) return;
    _input.clear();
    ref.read(notificationMuteActionsProvider).addWord(w);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final mute = ref.watch(notificationMuteProvider);
    final actions = ref.read(notificationMuteActionsProvider);
    final users = mute.users.toList()..sort();
    return ListView(key: const ValueKey('notifMute'), children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.md, RasqSpacing.page, RasqSpacing.sm),
        child: Text(l.settingsMuteBlockNotifMuteNote, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
      ),
      RasqSectionHeader(title: l.settingsMuteBlockNotifMuteWords),
      Padding(
        padding: const EdgeInsets.fromLTRB(RasqSpacing.page, 0, RasqSpacing.sm, RasqSpacing.sm),
        child: Row(children: [
          Expanded(
            child: TextField(
              key: const ValueKey('notifMute.input'),
              controller: _input,
              onSubmitted: (_) => _add(),
              decoration: InputDecoration(hintText: l.settingsMuteBlockWordsHint, isDense: true),
            ),
          ),
          TextButton(key: const ValueKey('notifMute.add'), onPressed: _add, child: Text(l.settingsMuteBlockWordsAdd)),
        ]),
      ),
      if (mute.words.isEmpty)
        Padding(padding: const EdgeInsets.all(RasqSpacing.page), child: RasqEmptyView(title: l.settingsMuteBlockNotifMuteNoWords))
      else
        for (final w in mute.words)
          RasqListTile(
            key: ValueKey('notifMute.word.$w'),
            title: w,
            chevron: false,
            trailing: RasqIconButton(key: ValueKey('notifMute.removeWord.$w'), icon: Icons.close, size: 18, tooltip: l.settingsMuteBlockWordsRemove, onPressed: () => actions.removeWord(w)),
          ),
      RasqSectionHeader(title: l.settingsMuteBlockNotifMuteUsers),
      if (users.isEmpty)
        Padding(padding: const EdgeInsets.all(RasqSpacing.page), child: RasqEmptyView(title: l.settingsMuteBlockNotifMuteNoUsers))
      else
        for (final u in users)
          RasqListTile(
            key: ValueKey('notifMute.user.$u'),
            title: '@$u',
            chevron: false,
            trailing: TextButton(key: ValueKey('notifMute.removeUser.$u'), onPressed: () => actions.removeUserKey(u), child: Text(l.settingsMuteBlockNotifMuteUnmute)),
          ),
    ]);
  }
}

/// ブロックしたリスト / クリップ (D-616): 一覧と解除。ブロックはリスト / クリップの「…」から。
class BlockedCollectionsView extends ConsumerWidget {
  const BlockedCollectionsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final items = ref.watch(blockedCollectionsProvider);
    String kindLabel(BlockedCollection c) => switch (c.kind) {
          BlockedCollectionKind.rasqList => l.settingsMuteBlockCollectionKindRasqList,
          BlockedCollectionKind.rasqClip => l.settingsMuteBlockCollectionKindRasqClip,
          BlockedCollectionKind.snsList => l.settingsMuteBlockCollectionKindSnsList(c.scope ?? ''),
          BlockedCollectionKind.snsClip => l.settingsMuteBlockCollectionKindSnsClip(c.scope ?? ''),
        };
    return ListView(key: const ValueKey('blockedCollections'), children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.md, RasqSpacing.page, RasqSpacing.sm),
        child: Text(l.settingsMuteBlockCollectionsHint, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
      ),
      // 自分を入れてよい人 (D-904、Central S-158)。RASQ アカウントのときだけ。
      if (ref.watch(hasRasqAccountProvider))
        RasqListTile(
          key: const ValueKey('blockedCollections.addPolicy'),
          title: l.collectionsAddPolicyTitle,
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const CollectionAddPolicyScreen())),
        ),
      if (items.isEmpty)
        Padding(padding: const EdgeInsets.all(RasqSpacing.page), child: RasqEmptyView(title: l.settingsMuteBlockCollectionsEmpty))
      else
        for (final c in items)
          RasqListTile(
            key: ValueKey('blockedCollections.row.${c.key}'),
            title: c.title,
            subtitle: kindLabel(c),
            chevron: false,
            trailing: TextButton(key: ValueKey('blockedCollections.unblock.${c.key}'), onPressed: () => ref.read(blockedCollectionsActionsProvider).unblock(c.key), child: Text(l.settingsMuteBlockCollectionUnblock)),
          ),
    ]);
  }
}
