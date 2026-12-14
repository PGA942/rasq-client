import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../shell/header_collapse.dart';
import '../../shell/headers.dart';
import '../../shell/scroll_memory.dart';
import '../../shell/rasq_shell.dart';
import '../../text/inline_spans.dart';
import '../child_safe/child_safe_providers.dart' show ChildSafeUserSearchBlocked, childGateProvider, childSafeSearchUsers, childUserSearchBlockReason;
import '../child_safe/child_safe_screens.dart' show ChildSafeBlockedView;
import '../search/search_filter_bar_view.dart' show SearchFilterBox;
import '../search/search_recent_users.dart' show recentSearchUsersProvider;
import 'dm_providers.dart';
import 'dm_search.dart';
import '../../l10n/l10n.dart';

/// DMホーム (全て / フォロー中): アイテム行コンポーネント(アイコン+右上テキスト+右下テキスト+`>`).
///
/// D-610: ヘッダーはホーム / 通知と同じくしまえる(右上の ↑、浮かべたアイコンで戻す)。検索欄は検索のページと同じ部品で、
/// 打つたびにルームを絞る(相手の名前 / @ハンドル / 最後のメッセージ)。並び替え・期間のチップも検索のページと同じ。
class DmScreen extends ConsumerStatefulWidget {
  const DmScreen({super.key});

  @override
  ConsumerState<DmScreen> createState() => _DmScreenState();
}

class _DmScreenState extends ConsumerState<DmScreen> {
  final _query = TextEditingController();

  @override
  void initState() {
    super.initState();
    _query.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentUserProvider);
    final filter = ref.watch(dmFilterProvider);
    final rooms = ref.watch(dmRoomsProvider).whenData((list) => filterDmRooms(list, _query.text, filter));
    final searching = _query.text.trim().isNotEmpty || filter.dirty;
    final collapsed = ref.watch(headerCollapsedProvider(dmHeaderArea));
    final tabs = [RasqTabItem(context.l10n.dmTabAll), RasqTabItem(context.l10n.dmTabFollowing)];
    return DefaultTabController(
      length: tabs.length,
      child: Scaffold(
        appBar: collapsed
            ? null
            : RasqNotificationHeader(
                me: me,
                onAvatarTap: () => RasqShell.openSidebar(context, ref),
                trailingKey: const ValueKey('dm.header.collapse'),
                trailingTooltip: context.l10n.homeHeaderCollapse,
                onTrailingTap: () => setHeaderCollapsed(ref, dmHeaderArea, true),
              ),
        body: Stack(children: [
          Column(children: [
            if (!collapsed)
              Row(children: [
                Expanded(child: RasqTabs(items: tabs, showChevron: false)),
                // DM のカスタマイズ (D-127): メインページの設定 = カスタム未設定の
                // 全 DM ページに適用される共通設定(tl.dm)。
                RasqIconButton(icon: Icons.settings, size: 20, onPressed: () => context.push(Routes.tlConfig('tl.dm')), tooltip: context.l10n.dmSettings),
              ]),
            Padding(
              // しまったときは、浮かべたアイコンの右に並ぶ(重ならない)。
              padding: EdgeInsets.fromLTRB(collapsed && !RasqRailScope.of(context) ? RasqSizes.minTap + RasqSpacing.md : RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, RasqSpacing.sm),
              child: SearchFilterBox(
                key: const ValueKey('dm.search'),
                controller: _query,
                hintText: context.l10n.dmSearchHint,
                filterProvider: dmFilterProvider,
                sortOptions: dmSortOptions,
                showSettings: false,
              ),
            ),
            Expanded(
              child: TabBarView(children: [
                _RoomList(rooms: rooms, searching: searching, onRefresh: () => ref.refresh(dmRoomsProvider.future)),
                RasqEmptyView(title: context.l10n.dmFollowingEmpty),
              ]),
            ),
          ]),
          if (collapsed)
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: RasqFloatingHomeHeader(
                key: const ValueKey('dm.header.floating'),
                expandKey: const ValueKey('dm.header.expand'),
                me: me,
                onExpand: () => setHeaderCollapsed(ref, dmHeaderArea, false),
              ),
            ),
        ]),
        // 新規メッセージ (D-045/D-046): 投稿と同じ + ボタン。ユーザーを選んで
        // コンポーザー付きのルームを開く(既存ルームが無くても始められる)。
        floatingActionButton: FloatingActionButton(
          // 画面ごとに違う Hero のタグ (D-374): 既定のタグは、タブの画面が同じルームに並ぶと重なる。
          heroTag: 'fab.dm',
          onPressed: () => _startNewDm(context, ref),
          tooltip: context.l10n.dmNewMessage,
          shape: const CircleBorder(),
          child: const Icon(Icons.add),
        ),
      ),
    );
  }
}

Future<void> _startNewDm(BuildContext context, WidgetRef ref) =>
    startNewDm(manager: ref.read(overlayManagerProvider), router: GoRouter.of(context), rooms: () => ref.read(dmRoomsProvider).value ?? const <DmRoom>[]);

/// 新規メッセージ: 相手を選ぶシート → ルーム(コンポーザー付き)。DM の + と、ホーム画面のショートカット「メッセージを作成」(D-483)
/// から。Widget の外からも開けるよう [OverlayManager] と [GoRouter] を直接受ける。[rooms] は相手を選んでから読む
/// (起動直後のショートカットでは、シートを出した時点でまだ読み終えていないことがある)。
Future<void> startNewDm({required OverlayManager manager, required GoRouter router, required List<DmRoom> Function() rooms}) async {
  // ユーザーの候補を探す FOW (2026-11-26: 前は下からのシート)。検索の入力欄と、検索の「最近の人」と同じ横の並び(打つと候補に替わる)。
  final picked = await manager.showFow<UserSummary>(
    id: dmNewSheetId,
    spec: FowSpec(title: appL10n.dmNewMessage, cancelText: appL10n.usersCancel, initialHeightFactor: 0.45, minHeightFactor: 0.3, maxHeightFactor: 0.85),
    builder: (_, _) => const _UserPickSheet(),
  );
  if (picked == null) return;
  // 既存ルームがあればそれを開く(重複ルームを作らない)。
  final existing = rooms().where((r) => r.peer.id == picked.id).firstOrNull;
  final room = existing ?? DmRoom(id: 'dm:${picked.id}', peer: picked);
  // 書くために開くので、流れの一覧(D-926)は飛ばしてコンポーザーのある画面へ。
  unawaited(router.push(Routes.dmRoom(room.peer.id, all: true), extra: room));
}

/// 新規メッセージのシートの id。
const dmNewSheetId = 'dm.new';

/// 相手を選ぶシート: 検索欄 + 結果リスト。選択で ルーム画面(コンポーザー付き)へ。
class _UserPickSheet extends ConsumerStatefulWidget {
  const _UserPickSheet();
  @override
  ConsumerState<_UserPickSheet> createState() => _UserPickSheetState();
}

class _UserPickSheetState extends ConsumerState<_UserPickSheet> {
  String _q = '';
  Future<List<UserSummary>>? _results;

  // 見守りでユーザーの検索を止めていれば探さない(呼ぶ直前と結果のあとに今の許可を見る。#24)。
  void _search(String q) {
    final session = ref.read(currentSnsSessionProvider);
    setState(() {
      _q = q.trim();
      _results = _q.isEmpty || session == null ? null : childSafeSearchUsers(() => ref.read(childGateProvider), session, _q, limit: 20);
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // 開いているあいだに止めたら、出ている結果も消す (#24)。
    if (childUserSearchBlockReason(ref.watch(childGateProvider)) case final why?) {
      return Padding(padding: const EdgeInsets.all(RasqSpacing.page), child: ChildSafeBlockedView(key: const ValueKey('dm.userSearch.blocked'), message: why));
    }
    void pick(UserSummary u) => ref.read(overlayManagerProvider).close(dmNewSheetId, result: u);
    final recent = [for (final e in ref.watch(recentSearchUsersProvider)) e.user];
    return ListView(padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, RasqSpacing.md), children: [
      RasqSearchBar(key: const ValueKey('dm.userSearch.input'), hintText: context.l10n.dmUserSearchHint, onChanged: _search),
      const SizedBox(height: RasqSpacing.sm),
      // 打つまでは「最近の人」、打つと候補(同じ横の並び)。
      if (_results == null)
        recent.isEmpty
            ? Text(context.l10n.dmUserSearchIntro, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant))
            : _UserRow(key: const ValueKey('dm.userSearch.recent'), users: recent, onPick: pick)
      else
        FutureBuilder(
          future: _results,
          builder: (context, snap) {
            if (!snap.hasData && snap.error == null) return const SizedBox(height: 100, child: RasqLoading());
            if (snap.error case final ChildSafeUserSearchBlocked e) return ChildSafeBlockedView(message: e.message);
            final users = snap.data ?? const <UserSummary>[];
            if (users.isEmpty) return RasqEmptyView(title: context.l10n.dmUserNotFound);
            return _UserRow(key: const ValueKey('dm.userSearch.results'), users: users, onPick: pick);
          },
        ),
    ]);
  }
}

class _RoomList extends StatelessWidget {
  const _RoomList({required this.rooms, required this.onRefresh, this.searching = false});
  final AsyncValue<List<DmRoom>> rooms;
  final Future<void> Function() onRefresh;

  /// 検索中 (D-610): 空なら「見つからない」。
  final bool searching;

  @override
  Widget build(BuildContext context) => rooms.when(
        loading: () => const RasqLoading(),
        error: (e, _) => RasqErrorView(code: e is SnsApiException ? e.code : ErrorCode.internalServerError.copyWith(message: '$e'), onRetry: onRefresh, retryLabel: context.l10n.dmRetry),
        data: (list) => RefreshIndicator(
          onRefresh: onRefresh,
          child: list.isEmpty
              ? ListView(physics: const AlwaysScrollableScrollPhysics(), children: [
                  const SizedBox(height: 120),
                  if (searching) RasqEmptyView(key: const ValueKey('dm.search.empty'), title: context.l10n.dmSearchEmpty) else RasqEmptyView(title: context.l10n.dmEmptyTitle, hint: context.l10n.dmEmptyHint),
                ])
              // 位置を覚える (D-504): タブを切り替えて戻っても前の位置から。
              : RememberScroll(
                  id: 'dm.rooms',
                  builder: (context, controller) => ListView.separated(
                    controller: controller,
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const Divider(),
                    itemBuilder: (context, i) => _RoomRow(room: list[i], onTap: () => context.pushDmRoom(list[i])),
                  ),
                ),
        ),
      );
}

/// アイテム行コンポーネント (DM・フォロワー一覧・ミュート一覧・通知で共用予定).
class _RoomRow extends ConsumerWidget {
  const _RoomRow({required this.room, required this.onTap});
  final DmRoom room;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final last = room.lastPost;
    final mine = last != null && last.author.id != room.peer.id;
    // 見守り (#23): 部屋の中で見せない本文は、一覧の最新の 1 行にも出さない(今の制限を watch して、変われば判定し直す)。
    final hidden = last != null && ref.watch(childGateProvider).postHidden(last);
    return InkWell(
      onTap: onTap,
      child: Container(
        color: room.unreadCount > 0 ? scheme.primaryContainer.withValues(alpha: 0.25) : null,
        padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page, vertical: RasqSpacing.md),
        child: Row(children: [
          RasqAvatar(imageUrl: room.peer.avatarUrl, size: RasqSizes.avatarLg, presence: room.peer.presence, fallbackLabel: room.peer.displayName),
          const SizedBox(width: RasqSpacing.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(room.displayTitle, style: RasqTypography.displayName, maxLines: 1, overflow: TextOverflow.ellipsis)),
                if (room.kind == DmRoomKind.chat) const Padding(padding: EdgeInsets.only(left: 6), child: RasqPill(label: 'Chat', outlined: true)),
              ]),
              const SizedBox(height: 2),
              if (hidden)
                Text(context.l10n.dmLastMessageHidden, key: const ValueKey('dm.lastHidden'), style: RasqTypography.bodySmall.copyWith(color: scheme.onSurfaceVariant, fontStyle: FontStyle.italic), maxLines: 1, overflow: TextOverflow.ellipsis)
              else if (last != null)
                RasqRichText(
                  [if (mine) RasqTextSpan(context.l10n.dmYouPrefix, bold: true), ...InlineSpans.parse(last.body.isEmpty ? (last.media.isNotEmpty ? context.l10n.dmMediaPlaceholder : '') : last.body)],
                  style: RasqTypography.bodySmall.copyWith(color: scheme.onSurfaceVariant),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
            ]),
          ),
          const SizedBox(width: RasqSpacing.sm),
          if (last != null) RasqTimestamp(last.createdAt),
          Icon(Icons.chevron_right, color: scheme.onSurface),
        ]),
      ),
    );
  }
}

/// 人の横の並び(検索の「最近の人」と同じ見た目: アイコン + 名前)。押すと選ぶ。
class _UserRow extends StatelessWidget {
  const _UserRow({super.key, required this.users, required this.onPick});
  final List<UserSummary> users;
  final ValueChanged<UserSummary> onPick;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 100,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: users.length,
          separatorBuilder: (_, _) => const SizedBox(width: RasqSpacing.xs),
          itemBuilder: (context, i) {
            final u = users[i];
            return SizedBox(
              key: ValueKey('dm.userSearch.user.${u.id}'),
              width: 72,
              child: InkWell(
                borderRadius: BorderRadius.circular(RasqSizes.radiusSm),
                onTap: () => onPick(u),
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    RasqAvatar(imageUrl: u.avatarUrl, size: 48, fallbackLabel: u.displayName),
                    const SizedBox(height: 4),
                    Text(u.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: RasqTypography.caption),
                    Text('@${u.handle}', maxLines: 1, overflow: TextOverflow.ellipsis, style: RasqTypography.caption.copyWith(fontSize: 10, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                  ]),
                ),
              ),
            );
          },
        ),
      );
}
