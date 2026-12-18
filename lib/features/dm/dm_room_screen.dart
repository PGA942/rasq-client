import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../shell/headers.dart';
import '../../shell/third_column.dart';
import '../compose/compose_target.dart';
import '../compose/composer_sheet.dart';
import '../home/post_row.dart';
import 'dm_layout.dart';
import 'dm_message_list.dart';
import 'dm_providers.dart';
import 'dm_threads.dart';
import '../settings/settings_dsl.dart';
import '../home/timeline_providers.dart';
import '../../l10n/l10n.dart';

/// DMルーム: ページヘッダー(相手名) + ルームタイムライン(通常投稿の使い回し).
/// 送信は**常駐 stick コンポーザー** (D-050): ページを開くと縮小状態で置かれ、
/// 送信後も残る(ページ遷移で自動消滅 D-048)。
class DmRoomScreen extends ConsumerStatefulWidget {
  const DmRoomScreen({super.key, required this.peerId, this.room, this.branch, this.all = false});
  final String peerId;
  final DmRoom? room;

  /// この流れ(スレッド)だけを出す (D-926)。送るとこの流れへの返信になる。
  final String? branch;

  /// 流れの一覧(ひと区切りの画面、D-926)を飛ばして、ぜんぶの流れを並べる。
  final bool all;

  @override
  ConsumerState<DmRoomScreen> createState() => _DmRoomScreenState();
}

class _DmRoomScreenState extends ConsumerState<DmRoomScreen> {
  /// 常駐 stick (D-050)。このページへ戻ってきたときも無ければ置き直す。
  bool _composerScheduled = false;
  bool _composerDismissed = false; // ✕ で閉じた(このページ滞在中は再表示しない)

  /// 開いて読み込めたら、ルームの一覧(未読の数 = DM タブのバッジ)を読み直す。Mastodon は開いた会話を
  /// プラグインが既読にするので、読み直さないとバッジが消えなかった。
  bool _roomsRefreshed = false;

  /// ↓(いちばん新しい DM へ、D-926)。並びはどの表示でも、いちばん新しいものが先頭(新しいのが下のときは逆向きの一覧)。
  final _scroll = ScrollController();
  bool _awayFromLatest = false;

  /// + で新しい流れのコンポーザーを開いている間(常駐のコンポーザーを置き直さない)。
  bool _newThreadOpen = false;

  /// 流れの最後の 1 通 (D-976)。常駐のコンポーザーはいつもここへ返信する(新しい 1 通が来れば追いかける)。
  final ValueNotifier<Post?> _threadEnd = ValueNotifier<Post?>(null);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      final away = _scroll.hasClients && _scroll.offset > 240;
      if (away != _awayFromLatest) setState(() => _awayFromLatest = away);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _threadEnd.dispose();
    super.dispose();
  }

  void _toLatest() {
    if (_scroll.hasClients) _scroll.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);
  }

  /// + (D-926): 新しい流れ(返信ではない DM)を書く。流れの画面の常駐コンポーザー(その流れへの返信)は、書き終えるまで下げる。
  Future<void> _newThread(DmRoom room) async {
    final manager = ref.read(overlayManagerProvider);
    final kind = DynamicTimelines.forRoom(room);
    setState(() => _newThreadOpen = true);
    manager.close(composerFowId);
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    try {
      await showComposer(ref, ComposeDm(room), column: fowColumnOf(context), onPosted: (_) {
        ref.read(timelineProvider(kind).notifier).refresh();
        ref.invalidate(dmRoomsProvider);
      });
    } finally {
      if (mounted) {
        setState(() {
          _newThreadOpen = false;
          _composerDismissed = false;
        });
      }
    }
  }

  void _ensureComposer(DmRoom room, {Post? replyTo}) {
    if (_newThreadOpen || _composerDismissed || _composerScheduled || ref.read(overlayManagerProvider).contains(composerFowId)) return;
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return; // 最前面のときだけ
    _composerScheduled = true;
    final kind = DynamicTimelines.forRoom(room);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        if (!mounted) return;
        // 流れの画面 (D-926) は、その流れのいちばん新しいメッセージへの返信(宛先と公開範囲は返信先から引き継ぐ)。
        // D-976: 流れの画面では、返信でつながっていない 1 通のまとまりでも、最後の 1 通への返信にする(流れが分かれない)。
        final target = replyTo == null ? ComposeDm(room) : ComposeReply(replyTo);
        await showComposer(ref, target, resident: true, column: fowColumnOf(context), replyFollows: replyTo == null ? null : _threadEnd, onPosted: (_) {
          ref.read(timelineProvider(kind).notifier).refresh();
          ref.invalidate(dmRoomsProvider);
        });
        // 遷移直後はナビゲーターが未反映のことがあるので 1 フレーム待つ。
        if (!mounted) return;
        await WidgetsBinding.instance.endOfFrame;
        if (mounted && !_newThreadOpen && (ModalRoute.of(context)?.isCurrent ?? false)) _composerDismissed = true;
      } finally {
        _composerScheduled = false;
      }
    });
  }

  Future<void> _viewMenu(BuildContext ctx) async {
    final box = ctx.findRenderObject() as RenderBox;
    final view = ref.read(settingsAreaProvider(dmViewArea)).value ?? const <String, Object?>{};
    final l10n = context.l10n;
    final pick = await ref.read(overlayManagerProvider).showDropdown<String>(id: 'dm.view', anchor: box.localToGlobal(Offset.zero) & box.size, dense: true, items: [
      RasqDropdownItem(l10n.dmViewNewestBottom, dmViewNewestBottomKey, checked: view[dmViewNewestBottomKey] == true),
      RasqDropdownItem(l10n.dmViewLegacy, dmViewLegacyKey, checked: view[dmViewLegacyKey] == true),
    ]);
    if (pick == null) return;
    await ref.read(settingsAreaProvider(dmViewArea).notifier).set(pick, view[pick] != true);
  }

  @override
  Widget build(BuildContext context) {
    final peerId = widget.peerId;
    final rooms = ref.watch(dmRoomsProvider).value;
    final resolved = widget.room ?? rooms?.where((r) => r.peer.id == peerId).firstOrNull;
    final kind = resolved == null ? DynamicTimelines.dm(peerId) : DynamicTimelines.forRoom(resolved);
    final tl = ref.watch(timelineProvider(kind));
    final notifier = ref.read(timelineProvider(kind).notifier);
    if (tl.hasValue && !_roomsRefreshed) {
      _roomsRefreshed = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.invalidate(dmRoomsProvider);
      });
    }
    final session = ref.watch(currentSnsSessionProvider);
    final actions = session?.actions ?? const [];
    final title = resolved?.displayTitle ?? tl.value?.posts.where((p) => p.author.id == peerId).firstOrNull?.author.displayName ?? 'DM';
    final view = ref.watch(settingsAreaProvider(dmViewArea)).value ?? const <String, Object?>{};
    final legacy = view[dmViewLegacyKey] == true;
    final newestBottom = view[dmViewNewestBottomKey] == true;
    final posts = tl.value?.posts ?? const <Post>[];
    final accountKind = posts.firstOrNull?.account.kind ?? session?.account.kind;
    // ひと区切りの画面 (D-926): Fediverse の 1 対 1 の DM は、まず流れ(スレッド)の一覧。前の表示(レガシー)では出さない。
    // まだ 1 通も無ければ一覧は出さない(書くところから)。
    final threadList = widget.branch == null && !widget.all && !legacy && posts.isNotEmpty && dmShowsThreadList(resolved, accountKind);
    final branches = threadList || widget.branch != null ? watchDmBranches(ref, posts) : const <DmBranch>[];
    final branch = widget.branch == null ? null : branches.where((b) => b.key == widget.branch).firstOrNull;
    // 常駐のコンポーザーは流れの一覧には置かない(+ で新しい流れ / 行を押して流れの中で返信)。
    // 流れの中では、いつも流れの最後の 1 通へ返信する (D-976。前は返信でつながっていない 1 通のまとまりだけふつうの DM だった)。
    final threadEnd = branch?.latest;
    if (threadEnd != null && _threadEnd.value?.id != threadEnd.id) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _threadEnd.value = threadEnd);
    }
    if (tl.hasValue && resolved != null && !threadList && (widget.branch == null || branch != null)) _ensureComposer(resolved, replyTo: threadEnd);
    final peer = resolved?.peer ?? posts.where((p) => p.author.id == peerId).firstOrNull?.author;
    void openBranch(DmBranch b) => context.push(Routes.dmRoom(peerId, branch: b.key), extra: resolved);
    final fabs = Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
      // ↓ = いちばん新しい DM へ。流れの一覧では、いちばん新しいメッセージのある流れを開く。
      if (threadList ? branches.isNotEmpty : _awayFromLatest)
        FloatingActionButton.small(
          key: const ValueKey('dm.fab.latest'),
          heroTag: 'fab.dm.latest',
          tooltip: context.l10n.dmJumpLatest,
          onPressed: threadList ? () => openBranch(branches.reduce((a, b) => b.latest.createdAt.isAfter(a.latest.createdAt) ? b : a)) : _toLatest,
          child: Icon(threadList || newestBottom ? Icons.arrow_downward : Icons.arrow_upward),
        ),
      // + = 新しい流れで始める(Fediverse の DM、返信ではない DM)。ぜんぶを並べる表示では常駐のコンポーザーがそれなので出さない。
      if (resolved != null && (threadList || widget.branch != null)) ...[
        const SizedBox(height: RasqSpacing.sm),
        FloatingActionButton(
          key: const ValueKey('dm.fab.newThread'),
          heroTag: 'fab.dm.newThread',
          tooltip: context.l10n.dmNewThread,
          shape: const CircleBorder(),
          onPressed: () => _newThread(resolved),
          child: const Icon(Icons.add),
        ),
      ],
    ]);
    return Scaffold(
      floatingActionButton: tl.hasValue ? fabs : null,
      appBar: RasqPageHeader(
        title: branch == null ? title : (dmBranchHead(branch) ?? context.l10n.dmBranchUntitled),
        // このページだけの DM 設定 (D-127: 未設定なら tl.dm の共通設定が効く)。
        actions: [
          // 流れの一覧から、ぜんぶの流れを並べる表示へ (D-926)。
          if (threadList)
            RasqIconButton(
              key: const ValueKey('dm.threads.all'),
              icon: Icons.forum_outlined,
              size: 20,
              tooltip: context.l10n.dmThreadsShowAll,
              onPressed: () => context.push(Routes.dmRoom(peerId, all: true), extra: resolved),
            ),
          // 表示 (D-910): 新しいメッセージを下に / 前の表示(レガシー)。
          Builder(
            builder: (ctx) => RasqIconButton(
              key: const ValueKey('dm.view'),
              icon: Icons.view_agenda_outlined,
              size: 20,
              tooltip: context.l10n.dmViewOptions,
              onPressed: () => _viewMenu(ctx),
            ),
          ),
          RasqIconButton(icon: Icons.settings, size: 20, tooltip: context.l10n.dmRoomSettings, onPressed: () => context.push(Routes.tlConfig('tl.${kind.id}'))),
        ],
      ),
      body: tl.when(
        loading: () => const RasqLoading(),
        error: (e, _) => RasqErrorView(code: e is SnsApiException ? e.code : ErrorCode.internalServerError.copyWith(message: '$e'), onRetry: notifier.refresh, retryLabel: context.l10n.dmRetry),
        data: (s) => RefreshIndicator(
          onRefresh: notifier.refresh,
          child: threadList && peer != null
              ? DmThreadList(peer: peer, branches: branches, unread: resolved?.unreadCount ?? 0, onOpen: openBranch, tags: dmTopicTags(s.posts), onTag: (t) => context.pushTrend(t))
              : s.posts.isEmpty
                  ? ListView(physics: const AlwaysScrollableScrollPhysics(), children: [const SizedBox(height: 120), RasqEmptyView(title: context.l10n.dmRoomEmpty)])
                  : legacy
                      ? ListView.separated(
                          controller: _scroll,
                          physics: const AlwaysScrollableScrollPhysics(),
                          reverse: newestBottom,
                          itemCount: s.posts.length,
                          separatorBuilder: (_, _) => const Divider(),
                          itemBuilder: (context, i) => PostRow(post: s.posts[i], actions: actions, onAction: (a, {args = const {}}) => notifier.perform(s.posts[i], a, args: args), onTap: () => context.pushPost(s.posts[i]), selectableBody: true),
                        )
                      : DmMessageList(posts: s.posts, actions: actions, newestBottom: newestBottom, onAction: notifier.perform, branchKey: widget.branch, controller: _scroll),
        ),
      ),
    );
  }
}
