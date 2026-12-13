import 'dart:async';

import 'package:flutter/material.dart' hide Page;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rasq_design/rasq_design.dart' hide RasqNotice;
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';
import 'package:rasq_store/rasq_store.dart';

import '../announcements/announcement_providers.dart' show snsAnnouncementsSupportedProvider;
import '../../backend/rasq_account.dart';
import '../../l10n/l10n.dart';
import '../../backend/rasq_account_page_api.dart';
import '../settings/settings_dsl.dart';
import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../shell/header_collapse.dart';
import '../../shell/headers.dart';
import '../home/create_fow.dart' show RadialCreateFab;
import '../../shell/rasq_shell.dart';
import '../../text/inline_spans.dart';
import '../../text/post_excerpt.dart';
import '../child_safe/child_safe_providers.dart' show childGateProvider;
import '../collections/collection_added_notice.dart';
import '../home/post_row.dart';
import '../home/timeline_providers.dart';
import '../users/user_list.dart';
import '../vc/astell_actions.dart';
import '../vc/astell_bookmarks.dart';
import '../vc/astell_links.dart';
import 'notification_node_view.dart';
import 'notification_nodes.dart';
import 'notification_prefs.dart';
import 'misskey_achievements.dart';
import 'misskey_achievements_screen.dart';
import 'notification_seen.dart';
import '../settings/blocked_words.dart' show blockedWordMatcherProvider;
import 'notification_mute.dart';

final notificationsProvider = FutureProvider<Page<NotificationItem>>((ref) async {
  ref.watch(currentAccountProvider);
  final s = ref.watch(currentSnsSessionProvider);
  if (s == null) return Page.empty();
  // チャイルドセーフ (D-454、セキュリティ確認 2026-10-09 の [9]): 通知に付いてくる投稿(返信 / メンション / 引用の本文、
  // リアクションされた投稿)にも、ホームと同じ保護者の表示制限を掛ける。見せない投稿は外し、通知そのものは残す。
  final gate = ref.watch(childGateProvider);
  final showAchievements = ref.watch(showMisskeyAchievementsProvider);
  final page = await s.notifications(limit: 40);
  await ref.read(userListHelperProvider).primeRelationships(page.items.expand((n) => n.actors.map((a) => a.id)));
  // 名前の絵文字 (D-560): 閲覧中のサーバーの絵文字を取りに行く(リモートの人の絵文字は UserSummary.emojis)。
  ref.read(emojiCacheProvider.notifier).request({for (final n in page.items) for (final a in n.actors) ...InlineSpans.emojiShortcodes(a.displayName)});
  // ブロックしたワード (D-615): 届いた投稿(メンション / 返信 / 引用 / リノート)が当たる通知は外す。
  final words = ref.watch(blockedWordMatcherProvider);
  // 通知のミュート (D-725): 人と言葉。
  final items = ref.watch(notificationMuteProvider).filter(words.filterNotifications(gate.supervised ? gate.filterNotifications(page.items) : page.items));
  if (!showAchievements) return Page(items: items.where((n) => !n.isAchievement).toList(), nextCursor: page.nextCursor);
  return identical(items, page.items) ? page : Page(items: items, nextCursor: page.nextCursor);
});

/// 未読の通知数(現在の SNS アカウント分)。RASQ アカウント FOW の左端バッジ
/// (D-138)が使う。取得前・未ログインは 0。未読 = SNS が既読と言っていなくて、見たところより新しい (D-557)。
final unreadNotificationCountProvider = Provider<int>((ref) {
  final seen = ref.watch(notificationSeenProvider);
  return ref.watch(notificationsProvider).value?.items.where(seen.unread).length ?? 0;
});

/// 通知 (D-590: タブとノード). 4 tile types (アクション系 / フォロー系 / 投稿タイル系 / タイマー系),
/// 長押しドロップダウン(一括既読・通知オフ)は下ナビ側、⚙ = 通知プロファイル設定.
///
/// タブ (D-590): 最初からある「すべて」「フォロー中」「メンション」(+ RASQ アカウントにログイン中は「RASQ」)と、「+」で足したタブ。
/// タブの中身は TL と同じノード(通知ノード / RASQ の通知 / 開始通知の予定 / セクション + 時系列順・検索絞り込み)で組み、
/// 「カスタマイズ」で TL と同じ画面を開く([NotificationNodeView])。**push 通知はノードの外**(ノードは画面の表示だけ)。
///
/// 青いハイライト (D-557): 読み込んだ通知のうち、**読み込む前に見たところより新しいもの**だけ。画面に出したら見たところを
/// いちばん新しい通知まで進めるので、次に読み直したときには消える(前は Misskey が既読を返さず、ずっと青いままだった)。
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key, this.headerTrailing});

  /// ヘッダー右端の ↑(まだ押せない)の代わりに置く部品。第3カラムに出すときは第3カラムの設定ボタン (D-397)。
  final Widget? headerTrailing;

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  /// ハイライトを決めた読み込み(同じ読み込みの間は変えない)と、そのときの「見たところ」(アカウントごと)。
  final _pages = Set<Page<NotificationItem>>.identity();
  final Map<String, DateTime?> _since = {};
  final Map<String, Set<String>> _sinceIds = {};

  /// 新しく読み込んだら、そのときの見たところを覚えてから、見たところをいちばん新しい通知まで進める。
  /// いまのアカウントの分と、ノードが読んだほかのアカウントの分(アカウントごと)。
  void _onPage(Page<NotificationItem> page) {
    final seen = ref.read(notificationSeenProvider);
    if (_pages.contains(page) || !seen.ready) return;
    _pages.add(page);
    final newest = <String, DateTime>{};
    for (final n in page.items) {
      final k = n.account.key;
      if (newest[k] == null || n.createdAt.isAfter(newest[k]!)) newest[k] = n.createdAt;
    }
    // 読み込んだときの見たところを覚えておく(青いハイライトは、この読み込みの間は変えない)。見たところは、読み込んだだけでは
    // 進めない (D-908): タイルが画面に出た順に既読にする([_seen])。
    for (final k in newest.keys) {
      _since[k] = seen.of(k);
      _sinceIds[k] = seen.idsOf(k);
    }
  }

  bool _highlight(NotificationItem n) => isNotificationUnread(n, _since[n.account.key], seenIds: _sinceIds[n.account.key] ?? const {});

  /// タイルが画面に出た (D-908)。
  void _seen(NotificationItem n, List<NotificationItem> loaded) {
    // 端末から読み終える前でも覚える(読み終えたら、読んだ分と合わせる)。
    unawaited(ref.read(notificationSeenProvider.notifier).markItemSeen(n, loaded));
  }

  @override
  Widget build(BuildContext context) {
    final headerTrailing = widget.headerTrailing;
    final me = ref.watch(currentUserProvider);
    // RASQ の通知 (D-285): メンション / 返信 / 引用 / AsTell での引用。RASQ アカウントにログインしているときだけタブが出る。
    final rasq = ref.watch(orgateAccountProvider).value != null;
    final l10n = context.l10n;
    final admin = ref.watch(snsAnnouncementsSupportedProvider);
    final tabs = [for (final t in ref.watch(notifTabsProvider)) if ((t.id != 'rasq' || rasq) && (t.id != notifAdminTab || admin)) t];
    final items = ref.watch(notificationsProvider);
    final seen = ref.watch(notificationSeenProvider);
    final page = items.value;
    if (page != null) _onPage(page);
    // 見たところを読み終える前は、ハイライトしない(読み終えたら、その時点の見たところで決める)。
    final highlight = seen.ready ? _highlight : (NotificationItem _) => false;

    // 通知の表示形式 (D-238、設定 `appearance.notifications`): 最初に開くタブと、開始通知の予定の欄。
    final startFollowing = settingValue(ref, 'appearance.notifications', 'defaultTab', 'all') == 'following';
    final showReminders = settingValue(ref, 'appearance.notifications', 'showReminders', true) != false;
    final initial = startFollowing ? tabs.indexWhere((t) => t.id == 'following') : 0;
    // ヘッダーをしまう (D-609): ホームと同じ。右上の ↑ でしまい、浮かべたアイコンで戻す。第3カラムの通知(右端が設定ボタン)ではしまわない。
    final collapsed = headerTrailing == null && ref.watch(headerCollapsedProvider(notificationsHeaderArea));
    return DefaultTabController(
      // タブが増える / 減る / 並びが変わったら作り直す。
      key: ValueKey('notifications.tabs.${tabs.map((t) => t.id).join(',')}'),
      length: tabs.length,
      initialIndex: initial < 0 ? 0 : initial,
      child: Scaffold(
        appBar: collapsed
            ? null
            : RasqNotificationHeader(
                me: me,
                onAvatarTap: () => RasqShell.openSidebar(context, ref),
                trailing: headerTrailing,
                trailingKey: const ValueKey('notifications.header.collapse'),
                trailingTooltip: l10n.homeHeaderCollapse,
                onTrailingTap: () => setHeaderCollapsed(ref, notificationsHeaderArea, true),
              ),
        body: Stack(children: [
          Column(children: [
            // 「通知のタブを足す」と「通知プロファイル設定」は設定の画面だけに (D-609)。ここはタブの中身のカスタマイズだけ。
            if (!collapsed)
              Row(children: [
                Expanded(child: RasqTabs(items: [for (final t in tabs) RasqTabItem(t.title(l10n))], showChevron: false)),
                Builder(
                  builder: (bctx) => RasqIconButton(
                    key: const ValueKey('notifications.customize'),
                    icon: Icons.tune,
                    size: 20,
                    tooltip: l10n.notificationsCustomizeTab,
                    onPressed: () {
                      final i = DefaultTabController.of(bctx).index;
                      ref.read(routerProvider).push(Routes.tlConfig(tabs[i.clamp(0, tabs.length - 1)].scope));
                    },
                  ),
                ),
              ]),
            // 登録した開始通知 (D-160): 端末のローカル通知に入れた予定。
            if (showReminders && !collapsed) const AstellRemindersBlock(),
            Expanded(
              child: TabBarView(children: [
                for (final t in tabs)
                  NotificationNodeView(
                    key: ValueKey('notifications.view.${t.id}'),
                    scope: t.scope,
                    highlight: highlight,
                    onPage: _onPage,
                    onSeen: _seen,
                    emptyTitle: t.id == 'following' ? l10n.notificationsEmptyFollowing : null,
                  ),
              ]),
            ),
          ]),
          if (collapsed)
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: RasqFloatingHomeHeader(
                key: const ValueKey('notifications.header.floating'),
                expandKey: const ValueKey('notifications.header.expand'),
                me: me,
                onExpand: () => setHeaderCollapsed(ref, notificationsHeaderArea, false),
              ),
            ),
        ]),
        // 投稿の ＋ (D-609): ホームと同じ動き(タップ = 投稿、上下のスワイプ = Swing / AsTell)。
        floatingActionButton: const RadialCreateFab(scope: 'notifications', heroTag: 'fab.notifications'),
      ),
    );
  }
}

/// 通知プロファイル設定 (bottom sheet): tabs すべて/フォロー中/通知オン + toggles + 通知専用のアクセストークン.
Future<void> showNotificationPrefs(WidgetRef ref) {
  final manager = ref.read(overlayManagerProvider);
  final l10n = appL10n;
  return manager.showBottomSheet<void>(
    id: 'notifications.prefs',
    title: l10n.notificationsPrefsTitle,
    cancelText: null,
    confirmText: l10n.notificationsClose,
    builder: (ctx) => Consumer(builder: (ctx, r, _) {
      final prefs = r.watch(notificationPrefsProvider);
      final store = r.read(notificationPrefsProvider.notifier);
      return ListView(shrinkWrap: true, children: [
        RasqSwitchListTile(title: ctx.l10n.notificationsPrefEnabled, value: prefs.enabled, onChanged: store.setEnabled),
        for (final row in notificationPrefRowsOf(ctx.l10n))
          RasqSwitchListTile(
            title: row.$1,
            value: row.$2.every(prefs.isOn),
            onChanged: (v) {
              for (final k in row.$2) {
                store.setKind(k, v);
              }
            },
          ),
        RasqListTile(title: ctx.l10n.notificationsPushTitle, detail: ctx.l10n.notificationsPushDetail, onTap: () {
            ref.read(overlayManagerProvider).close('notifications.prefs');
            ref.read(routerProvider).push(Routes.settingsNotifyToken);
          }),
        const SizedBox(height: 8),
      ]);
    }),
  );
}

/// 下ナビ 通知/DM ボタン長押し: 全ての通知を既読 / フォロー中の通知を既読 / 通知オフ.
Future<void> showNotificationQuickMenu(WidgetRef ref, Rect anchor) async {
  final manager = ref.read(overlayManagerProvider);
  final l10n = appL10n;
  final pick = await manager.showDropdown<String>(id: 'notifications.quick', anchor: anchor, items: [
    RasqDropdownItem(l10n.notificationsQuickReadAll, 'readAll'),
    RasqDropdownItem(l10n.notificationsQuickReadFollowing, 'readFollowing'),
    RasqDropdownItem(l10n.notificationsQuickOff, 'off'),
  ]);
  switch (pick) {
    case 'readAll' || 'readFollowing':
      await markAllNotificationsRead(ref);
    case 'off':
      ref.read(notificationPrefsProvider.notifier).setEnabled(false);
  }
}

/// 通知を既読に: SNS の既読と、端末の「見たところ」をいま読み込んでいる通知のいちばん新しいものまで (D-557)。
Future<void> markAllNotificationsRead(WidgetRef ref) async {
  {
    {
      await ref.read(currentSnsSessionProvider)?.markNotificationsRead();
      // 端末の「見たところ」も、いま読み込んでいる通知のいちばん新しいものまで進める (D-557)。
      final items = ref.read(notificationsProvider).value?.items ?? const <NotificationItem>[];
      for (final key in {for (final n in items) n.account.key}) {
        final at = newestNotificationAt(items.where((n) => n.account.key == key));
        if (at != null) await ref.read(notificationSeenProvider.notifier).markSeen(key, at);
      }
      ref.invalidate(notificationsProvider);
    }
  }
}

/// 登録済みの AsTell 開始通知 (D-160): タップでルームへ、右端で解除。
class AstellRemindersBlock extends ConsumerWidget {
  const AstellRemindersBlock({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reminders = ref.watch(astellRemindersProvider).value ?? const <AstellReminder>[];
    if (reminders.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      RasqSectionHeader(title: context.l10n.notificationsRemindersHeader, topMargin: 0),
      for (final r in reminders)
        RasqListTile(
          title: r.title,
          subtitle: context.l10n.notificationsReminderSchedule(formatAstellSchedule(r.at)),
          leading: const Icon(Icons.notifications_active, color: RasqColors.accent),
          trailing: TextButton(
            onPressed: () async {
              final room = await ref.read(astellRoomProvider(r.roomId).future);
              if (!context.mounted) return;
              if (room != null) {
                await remindAstellRoom(context, ref, room);
              } else {
                await ref.read(localNotifierCancelProvider)(r);
              }
            },
            child: Text(context.l10n.notificationsReminderCancel),
          ),
          chevron: false,
          onTap: () async {
            final room = await ref.read(astellRoomProvider(r.roomId).future);
            if (room != null && context.mounted) await openAstellRoomTile(context, ref, room);
          },
        ),
      const Divider(height: 1),
    ]);
  }
}

/// 通知アイテム(4種) — 原典: UI_Elements「通知アイテム（4種）」.
class NotificationTile extends ConsumerWidget {
  const NotificationTile({super.key, required this.item, this.unread, this.showAccount = false});
  final NotificationItem item;

  /// 受け取ったアカウントを出す (D-590: 通知ノードで、ほかのアカウントの通知が混ざるとき)。
  final bool showAccount;

  /// 青く出すか (D-557)。null なら SNS の既読(`item.read`)で決める。
  final bool? unread;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final bg = (unread ?? !item.read) ? scheme.primaryContainer.withValues(alpha: 0.25) : null;
    final child = switch (item.kind.tile) {
      NotificationTileType.action => _ActionTile(item: item),
      NotificationTileType.follow => _FollowTile(item: item),
      NotificationTileType.postTile => _PostTile(item: item),
      NotificationTileType.timer => _TimerTile(item: item),
      NotificationTileType.system => _SystemTile(item: item),
    };
    return InkWell(
      // 長押しで通知の「…」と同じメニュー (D-725、「…」の無い行でも)。
      onLongPress: () => showNotificationTileMenu(context, ref, item),
      onTap: () {
        final systemType = item.misskeyType;
        if (item.isAchievement) {
          final id = item.achievementId ?? item.body;
          if (id != null && id.isNotEmpty) {
            // 通知のトロフィーのアイコンから出る FOW (D-704)。
            openAchievementDetails(context, item.account, SnsAchievement(id, item.createdAt), manager: ref.read(overlayManagerProvider), anchor: _leadIconRect(context));
          } else {
            Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => MisskeyAchievementsScreen(account: item.account)));
          }
        } else if (systemType == 'login' || systemType == 'createToken') {
          openMisskeyWeb(context, item.account, systemType!);
        } else if (item.post != null) {
          context.pushPost(item.post!);
        } else if (item.kind == NotificationKind.followRequest) {
          context.pushFollowRequests();
        } else if (item.actors.isNotEmpty) {
          context.pushUser(item.actors.first, account: item.account.key);
        }
      },
      child: Container(
        color: bg,
        padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page, vertical: RasqSpacing.md),
        child: !showAccount
            ? child
            : Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(context.l10n.notificationsToAccount('@${item.account.handle}@${item.account.instance}'),
                      key: ValueKey('notif.account.${item.id}'), style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant), maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                child,
              ]),
      ),
    );
  }
}

/// 行の中の頭のアイコン([NotificationLeadIcon])の画面上の場所(FOW をそこから出す、D-704)。見つからなければ null。
Rect? _leadIconRect(BuildContext row) {
  Rect? found;
  void visit(Element e) {
    if (found != null) return;
    if (e.widget is NotificationLeadIcon) {
      final box = e.findRenderObject();
      if (box is RenderBox && box.hasSize && box.attached) found = box.localToGlobal(Offset.zero) & box.size;
      return;
    }
    e.visitChildElements(visit);
  }

  (row as Element).visitChildElements(visit);
  return found;
}

/// システム通知 (D-045): サーバー/アプリ発の見出し + 本文。actors に依存しない。
class _SystemTile extends ConsumerWidget {
  const _SystemTile({required this.item});
  final NotificationItem item;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    // 見出しと本文の絵文字 (D-695): サーバーの絵文字に、通知が持ってきた絵文字を重ねる。
    final emojis = notificationEmojis(watchEmojisFor(ref, item.account), item);
    final l = context.l10n;
    final type = item.misskeyType;
    final title = switch (type) {
      'achievementEarned' => l.achievementsUnlocked,
      'login' => l.achievementsLogin,
      'createToken' => l.achievementsToken,
      _ => item.title ?? l.notificationsSystemFallbackTitle,
    };
    final id = item.achievementId ?? item.body;
    final body = item.isAchievement && id != null ? achievementLabel(l, id) :
        type == 'login' || type == 'createToken' ? '${l.achievementsWeb} · ${item.account.instance}' : item.body;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      NotificationLeadIcon(item: item, fallback: item.isAchievement ? Icons.emoji_events_outlined : Icons.campaign_outlined, color: scheme.primary, emojis: emojis),
      const SizedBox(width: RasqSpacing.md),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          RasqRichText(InlineSpans.parseSimple(title, emojis: emojis), style: RasqTypography.bodySmall.copyWith(fontWeight: FontWeight.w700)),
          if (body != null && body.isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: 2), child: RasqRichText(InlineSpans.parseSimple(body, emojis: emojis), style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant), maxLines: 3, overflow: TextOverflow.ellipsis)),
        ]),
      ),
      const SizedBox(width: RasqSpacing.sm),
      RasqTimestamp(item.createdAt),
    ]);
  }
}

/// 通知の「…」/ 長押し (D-725): この人の通知をミュート(何人もいれば人ごと、ミュート中ならやめる)・通知のミュートの一覧へ。
/// ミュートは端末だけ(SNS のミュートとは別)。ミュートすると通知の一覧から消えるので、知らせに「元に戻す」。
Future<void> showNotificationTileMenu(BuildContext context, WidgetRef ref, NotificationItem item) async {
  final l = context.l10n;
  final box = context.findRenderObject();
  final rect = box is RenderBox && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : Rect.zero;
  final mute = ref.read(notificationMuteProvider);
  final actions = ref.read(notificationMuteActionsProvider);
  final messenger = ScaffoldMessenger.maybeOf(context);
  String name(UserSummary u) => u.displayName.isEmpty ? '@${u.account.handle}' : u.displayName;
  final actors = item.actors.take(5).toList();
  final pick = await ref.read(overlayManagerProvider).showDropdown<String>(id: 'notif.menu', anchor: rect, dense: true, items: [
    for (var i = 0; i < actors.length; i++)
      mute.mutesUser(actors[i]) ? RasqDropdownItem(l.notificationsMuteUserOff(name(actors[i])), 'unmute:$i') : RasqDropdownItem(l.notificationsMuteUser(name(actors[i])), 'mute:$i'),
    RasqDropdownItem(l.notificationsMuteManage, 'manage'),
  ]);
  if (pick == null) return;
  if (pick == 'manage') {
    if (context.mounted) context.pushMuteBlock(notifications: true);
    return;
  }
  final [op, idx] = pick.split(':');
  final u = actors[int.parse(idx)];
  await actions.setUser(u, op == 'mute');
  if (op == 'mute') {
    messenger?.showSnackBar(SnackBar(
      content: Text(l.notificationsMuteUserDone(name(u))),
      action: SnackBarAction(label: l.notificationsMuteUndo, onPressed: () => actions.setUser(u, false)),
    ));
  }
}

/// 通知のアイコンを押した (D-449): その人のページへ。何人もいれば、名前から選ぶ。
/// [account] = 通知を受けたアカウント(人の id はそのサーバーのもの、D-469)。
Future<void> openNotificationActor(BuildContext context, WidgetRef ref, List<UserSummary> actors, {String? account}) async {
  if (actors.isEmpty) return;
  if (actors.length == 1) return context.pushUser(actors.first, account: account);
  final box = context.findRenderObject() as RenderBox;
  final pick = await ref.read(overlayManagerProvider).showDropdown<int>(id: 'notif.actors', anchor: box.localToGlobal(Offset.zero) & box.size, dense: true, items: [
    for (var i = 0; i < actors.length; i++) RasqDropdownItem(actors[i].displayName.isEmpty ? '@${actors[i].account.handle}' : actors[i].displayName, i),
  ]);
  if (pick != null && context.mounted) context.pushUser(actors[pick], account: account);
}

String _names(AppLocalizations l, List<String> names, int count) => switch (names) {
      [] => '',
      [final a] => l.notificationsActorsOne(a),
      [final a, final b] => l.notificationsActorsTwo(a, b),
      [final a, final b, ...] => l.notificationsActorsMore(a, b, count - 2),
    };

/// 文の中の名前だけを太字にする (D-484)。名前の絵文字も描く (D-560、閲覧中のサーバーの絵文字 + その人が持ってきた絵文字)。
/// [sentence] は名前の位置に渡した印を入れた文を返す。何人もいれば「A、B ほか n 人」の A / B をそれぞれ絵文字つきに。
List<RasqSpan> _boldNameSpans(AppLocalizations l, String Function(String name) sentence, List<UserSummary> actors, Map<String, Uri?> emojis) {
  const mark = '\u0000';
  // 人ごとの印(\u0001, \u0002)で「名前たち」の文を作り、あとで絵文字つきの名前に差し替える。
  final shown = actors.take(2).toList();
  final names = _names(l, [for (var i = 0; i < shown.length; i++) String.fromCharCode(1 + i)], actors.length);
  final out = <RasqSpan>[];
  final parts = sentence(mark).split(mark);
  for (var i = 0; i < parts.length; i++) {
    if (parts[i].isNotEmpty) out.add(RasqTextSpan(parts[i]));
    if (i == parts.length - 1) break;
    final buf = StringBuffer();
    void flush() {
      if (buf.isNotEmpty) out.add(RasqTextSpan(buf.toString(), bold: true));
      buf.clear();
    }

    for (final ch in names.runes) {
      if (ch >= 1 && ch <= shown.length) {
        flush();
        out.addAll(InlineSpans.name(shown[ch - 1], emojis: emojis, bold: true));
      } else {
        buf.writeCharCode(ch);
      }
    }
    flush();
  }
  return out;
}

/// アクション系: アイコンリスト(グループアバター) + 本文(DSL) + 投稿の省略.
class _ActionTile extends ConsumerWidget {
  const _ActionTile({required this.item});
  final NotificationItem item;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = RasqTokens.of(context);
    final emojis = notificationEmojis(watchEmojisFor(ref, item.account), item);
    final l10n = context.l10n;
    final reactions = (item.reactionsByActor.isNotEmpty ? item.reactionsByActor.values : [?item.reaction]).toSet();
    final (icon, color, sentence) = switch (item.kind) {
      NotificationKind.reaction => (Icons.add_reaction, tokens.live, l10n.notificationsActionReacted),
      NotificationKind.repost => (Icons.repeat, tokens.inVc, l10n.notificationsActionReposted),
      NotificationKind.pollEnded => (Icons.poll, scheme.primary, l10n.notificationsActionPollEnded),
      _ => (Icons.notifications_none, scheme.onSurfaceVariant, l10n.notificationsActionOther),
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        NotificationLeadIcon(item: item, fallback: icon, color: color, emojis: emojis, reaction: reactions.length == 1 ? reactions.first : null),
        const SizedBox(width: RasqSpacing.md),
        // アイコンからその人のページへ (D-449)。何人もいれば選ぶ。
        if (item.actors.isNotEmpty)
          Builder(
            builder: (bctx) => GestureDetector(
              key: ValueKey('notif.avatar.${item.id}'),
              behavior: HitTestBehavior.opaque,
              onTap: () => openNotificationActor(bctx, ref, item.actors, account: item.account.key),
              child: RasqGroupAvatar(users: item.actors, size: RasqSizes.avatarMd, maxVisible: 3),
            ),
          ),
        const Spacer(),
        RasqTimestamp(item.createdAt),
        // 通知の「…」(D-725): この人の通知をミュート など。
        Builder(builder: (bctx) => RasqIconButton(key: ValueKey('notif.more.${item.id}'), icon: Icons.more_horiz, size: 18, onPressed: () => showNotificationTileMenu(bctx, ref, item), tooltip: l10n.notificationsMenuTooltip)),
      ]),
      Padding(
        padding: const EdgeInsets.only(left: 24 + RasqSpacing.md, top: 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          RasqRichText(_boldNameSpans(l10n, sentence, item.actors, emojis), style: RasqTypography.bodySmall),
          // いくつかのリアクションがあれば並べる。1 つだけなら頭のアイコンがその絵文字 (D-695)。
          if (reactions.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              // リアクションの絵文字 (D-560): リモートの絵文字(`:name@host:`)は、その投稿の reactionEmojis から。
              child: Wrap(spacing: 4, children: [for (final r in reactions) _Reaction(r, emojis, remote: item.post?.reactionEmojis ?? const {}, viewer: item.account)]),
            ),
          if (item.post != null) Padding(padding: const EdgeInsets.only(top: 2), child: RasqRichText(InlineSpans.parse(item.post!.excerpt(l10n), emojis: item.post!.emojis.isEmpty ? emojis : {...emojis, ...item.post!.emojis}), style: RasqTypography.bodySmall.copyWith(color: scheme.onSurfaceVariant), maxLines: 2, overflow: TextOverflow.ellipsis)),
        ]),
      ),
    ]);
  }
}

class _Reaction extends StatelessWidget {
  const _Reaction(this.r, this.emojis, {this.remote = const {}, this.size = 18, this.viewer});
  final String r;
  final Map<String, Uri?> emojis;
  final double size;

  /// 通知を受けたアカウント(ほかのサーバーの絵文字を、そのサーバー越しに引く、D-761)。
  final AccountId? viewer;

  /// その投稿のリアクションの絵文字(`name@host` → URL、D-560)。
  final Map<String, Uri> remote;
  @override
  Widget build(BuildContext context) {
    if (r.startsWith(':') && r.endsWith(':') && r.length > 2) {
      final code = r.substring(1, r.length - 1);
      final url = remote[code] ?? remote[code.replaceAll('@.', '')] ?? emojis[code] ?? emojis[code.replaceAll('@.', '')];
      // まだ問い合わせていないサーバーの絵文字 (D-703): 問い合わせる(届けば表が替わって描き直す)。ほかのサーバーの絵文字は投稿の reactionEmojis から。
      final bare = code.replaceAll('@.', '');
      if (url == null && !bare.contains('@') && !emojis.containsKey(bare)) InlineSpans.onMissingEmoji?.call(bare, emojis);
      final shown = url ?? remoteEmojiFallbackUrl(code, viewer);
      return shown == null ? Text(r, style: RasqTypography.caption) : Image.network(webHtmlElementStrategy: rasqWebImageStrategy, shown.toString(), height: size, errorBuilder: (_, _, _) => Text(r, style: RasqTypography.caption));
    }
    // 画像の URL (D-695: プラグインの通知のアイコン)。
    final u = Uri.tryParse(r);
    if (u != null && (u.scheme == 'https' || u.scheme == 'http') && u.host.isNotEmpty) {
      return Image.network(webHtmlElementStrategy: rasqWebImageStrategy, r, width: size, height: size, fit: BoxFit.contain, errorBuilder: (_, _, _) => SizedBox(width: size, height: size));
    }
    return Text(r, style: TextStyle(fontSize: size * 0.85, height: 1.15));
  }
}

/// ほかのサーバーの絵文字の URL (D-761、ユーザー指定 2026-11-29「通知に来た外部鯖の絵文字についてもプレビューを有効に」):
/// 投稿の reactionEmojis などに URL が無いとき、Misskey 系は受けたサーバーの `/emoji/<name>@<host>.webp`(サーバーが
/// その絵文字の画像へ送ってくれる)。`name@.`(そのサーバーの絵文字)も同じ道。Misskey 系でなければ null。
Uri? remoteEmojiFallbackUrl(String code, AccountId? viewer) {
  if (viewer == null || viewer.kind != SnsKind.misskey || viewer.instance.isEmpty) return null;
  final at = code.indexOf('@');
  if (at <= 0) return null;
  final name = code.substring(0, at), host = code.substring(at + 1);
  final path = host == '.' || host.isEmpty ? '/emoji/$name.webp' : '/emoji/$name@$host.webp';
  return Uri.https(viewer.instance, path);
}

/// 通知の絵文字 (D-695): 閲覧中のサーバーの絵文字に、通知が持ってきた絵文字(プラグインの `emojis`)を重ねる。
Map<String, Uri?> notificationEmojis(Map<String, Uri?> server, NotificationItem item) => item.emojis.isEmpty ? server : withEmojiOwner({...server, ...item.emojis}, server);

/// 通知の頭のアイコン (D-695)。SNS プラグインが決めたアイコン([NotificationItem.icon]: 絵文字・`:name:`・画像の URL)、
/// 無ければリアクション 1 つの通知はその絵文字、どちらも無ければ種類ごとのアイコン([fallback])。
class NotificationLeadIcon extends StatelessWidget {
  const NotificationLeadIcon({super.key, required this.item, required this.fallback, required this.color, this.emojis = const {}, this.reaction});
  final NotificationItem item;
  final IconData fallback;
  final Color color;
  final Map<String, Uri?> emojis;
  final String? reaction;
  @override
  Widget build(BuildContext context) {
    final custom = item.icon ?? reaction;
    if (custom == null || custom.trim().isEmpty) return Icon(fallback, color: color, size: 24);
    return SizedBox(
      key: ValueKey('notif.icon.${item.id}'),
      width: 24,
      height: 24,
      child: FittedBox(fit: BoxFit.scaleDown, child: _Reaction(custom, emojis, remote: item.post?.reactionEmojis ?? const {}, size: 24, viewer: item.account)),
    );
  }
}

/// フォロー/リスト追加系: material icon + ユーザーアイコン + フォローボタン.
class _FollowTile extends ConsumerWidget {
  const _FollowTile({required this.item});
  final NotificationItem item;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final viewer = ref.watch(currentAccountProvider);
    final u = item.actors.firstOrNull;
    final l10n = context.l10n;
    final (icon, sentence) = switch (item.kind) {
      NotificationKind.follow => (Icons.person_add_alt_1, l10n.notificationsFollowFollowed),
      NotificationKind.followRequest => (Icons.person_add_alt_1_outlined, l10n.notificationsFollowRequested),
      NotificationKind.followAccepted => (Icons.how_to_reg, l10n.notificationsFollowAccepted),
      _ => (Icons.playlist_add, l10n.notificationsFollowListAdded),
    };
    final st = (u == null || viewer == null) ? const FollowState() : ref.watch(followStateOfProvider((viewer: viewer.key, user: '${viewer.kind.name}:${viewer.instance}:${u.id}')));
    return Row(children: [
      NotificationLeadIcon(item: item, fallback: icon, color: scheme.primary, emojis: notificationEmojis(watchEmojisFor(ref, item.account), item)),
      const SizedBox(width: RasqSpacing.md),
      if (u != null) RasqAvatar(key: ValueKey('notif.avatar.${item.id}'), imageUrl: u.avatarUrl, size: RasqSizes.avatarMd, fallbackLabel: u.displayName, onTap: () => context.pushUser(u, account: item.account.key)),
      const SizedBox(width: RasqSpacing.sm),
      Expanded(child: RasqRichText(_boldNameSpans(l10n, sentence, [?u], watchEmojisFor(ref, item.account)), style: RasqTypography.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis)),
      if (u != null && item.kind != NotificationKind.followRequest) RasqTogglePillButton(label: l10n.notificationsFollowButton, activeLabel: l10n.notificationsFollowingButton, active: st.following, onPressed: () => ref.read(userListHelperProvider).toggleFollow(u)),
      if (item.kind == NotificationKind.followRequest) const Icon(Icons.chevron_right),
    ]);
  }
}

/// 投稿タイル系(返信・引用・メンション): 省略表示コンポーネント内包 → PostRow をそのまま.
class _PostTile extends ConsumerWidget {
  const _PostTile({required this.item});
  final NotificationItem item;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = item.post;
    final scheme = Theme.of(context).colorScheme;
    final actions = ref.watch(currentSnsSessionProvider)?.actions ?? const <ActionDescriptor>[];
    final label = switch (item.kind) { NotificationKind.reply => context.l10n.notificationsPostReply, NotificationKind.quote => context.l10n.notificationsPostQuote, _ => context.l10n.notificationsPostMention };
    if (p == null) return Text(label, style: RasqTypography.bodySmall);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Icon(Icons.subdirectory_arrow_left, size: 16, color: scheme.onSurfaceVariant), const SizedBox(width: 4), Text(label, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant))]),
      Padding(
        padding: const EdgeInsets.only(left: 0),
        child: PostRow(post: p, actions: actions, onAction: (a, {args = const {}}) => ref.read(timelineProvider(TimelineKind.home).notifier).perform(p, a, args: args), onTap: () => context.pushPost(p), dense: true, compactQuote: true),
      ),
    ]);
  }
}

/// タイマー通知: 投稿カード(埋め込みサイズ)を内包 (VC開始 / タイマー付きブックマーク).
class _TimerTile extends StatelessWidget {
  const _TimerTile({required this.item});
  final NotificationItem item;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      RasqSkinIcon(Icons.bookmark, color: RasqColors.accent, size: 24),
      const SizedBox(width: RasqSpacing.md),
      Expanded(child: Text(item.kind == NotificationKind.vc ? context.l10n.notificationsTimerAstell : context.l10n.notificationsTimerBookmark, style: RasqTypography.bodySmall.copyWith(color: scheme.onSurface))),
    ]);
  }
}

/// RASQ の通知 (D-285) の 1 件。押すと、その投稿のスレッドへ。
class RasqNoticeTile extends ConsumerWidget {
  const RasqNoticeTile({super.key, required this.notice});
  final RasqNotice notice;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = notice;
    final gate = ref.watch(childGateProvider);
    final scheme = Theme.of(context).colorScheme;
    // RASQ リスト / クリップに入れられた (D-904、Central S-158): 開く / 抜ける / 作った人をブロック / 入れてよい人の設定。
    if (n.kind == RasqNotice.collectionAddedKind && n.collection != null) return CollectionAddedNoticeTile(notice: n);
    return RasqListTile(
      key: ValueKey('rasqNotice.${n.id}'),
      leading: Stack(clipBehavior: Clip.none, children: [
        // アイコンからその人の RASQ のページへ (D-449)。
        RasqAvatar(
          key: ValueKey('rasqNotice.${n.id}.avatar'),
          imageUrl: n.actor?.avatarUrl,
          size: RasqSizes.avatarSm,
          fallbackLabel: n.actor?.label ?? 'R',
          onTap: n.actor == null ? null : () => context.pushRasqAccount(n.actor!.handle),
        ),
        Positioned(
          right: -4,
          bottom: -4,
          child: CircleAvatar(
            radius: 9,
            backgroundColor: scheme.surface,
            child: Icon(switch (n.kind) { 'post.mention' => Icons.alternate_email, 'post.reply' => Icons.reply, 'astell.quote' => Icons.graphic_eq, 'swing.invite' => Icons.groups, 'swing.notify' => Icons.waves, _ => Icons.format_quote }, size: 12, color: scheme.primary),
          ),
        ),
      ]),
      title: n.title,
      // チャイルドセーフ (D-454、[9]): 抜粋が見せない内容なら出さない(開いた先の投稿は、詳細の側で止める)。
      subtitle: gate.textHidden(n.body) ? null : n.body,
      // Swing の通知 (D-424): その人の Swing のビューワーへ(招待ならプラグインのページから一緒に入る)。
      onTap: n.isSwing && n.actor != null
          ? () => context.push(Routes.swing(n.actor!.handle))
          : n.postId == null
              ? null
              : () => context.push(Routes.rasqPost(n.postId!)),
    );
  }
}
