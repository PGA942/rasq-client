import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_store/rasq_store.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../app/router.dart' show Routes;
import '../child_safe/child_safe_providers.dart' show childGateProvider;
import '../../shell/headers.dart';
import '../../shell/page_panes.dart';
import '../clips/clip_providers.dart';
import '../clips/host_clips.dart' show hostClipsProvider;
import '../collections/rasq_collection_form.dart';
import '../collections/initial_icon.dart' show bindInitialIcon;
import '../../backend/rasq_collections_api.dart' show RasqCollectionKind;
import '../device_plans/device_plan_sources.dart';
import '../home/post_row.dart';
import '../home/timeline_providers.dart';
import '../vc/astell_actions.dart';
import '../plugins/slot_plugins.dart' show rootMessengerKeyProvider;
import '../post/post_bookmark_button.dart';
import '../vc/astell_bookmarks.dart';
import '../vc/astell_tile.dart';
import '../../l10n/l10n.dart';

final favoritesProvider = FutureProvider.autoDispose<List<Post>>((ref) async => ref.watch(favoritesForAccountProvider(ref.watch(currentAccountProvider)?.key).future));

/// アカウントごとのブックマーク (D-905: ブックマークのページはリストと同じくアカウントごとのタブ)。null = いまのアカウント。
final favoritesForAccountProvider = FutureProvider.autoDispose.family<List<Post>, String?>((ref, key) async {
  final s = key == null ? ref.watch(currentSnsSessionProvider) : ref.watch(sessionForAccountProvider(key));
  if (s == null) return const [];
  // ブックマークを持たない SNS(Bluesky など)は読まない (D-369): RASQ クリップだけを出す。
  if (bookmarkActionOf(s) == null) return const [];
  // チャイルドセーフ (D-407、指摘 #26): ブックマークにも、ホームと同じ保護者の表示制限を掛ける。
  final gate = ref.watch(childGateProvider);
  final items = gate.filterPosts((await s.favorites(limit: 40)).items);
  // 一覧の投稿はブックマーク済み (D-365): 🔖 / アクションが「外す」になるように状態を入れておく
  // (Misskey の投稿はお気に入り済みかを返さない)。
  final action = bookmarkActionOf(s);
  if (action != null) {
    final store = ref.read(actionStateProvider.notifier);
    store.applyAll({for (final p in items) (postKey: p.key, actionId: action.id): store.of(p.key, action.id).copyWith(done: true)});
  }
  return items;
});

/// 一覧から外した投稿(取り直すまで隠す)(D-365)。
class _RemovedBookmarks extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  void add(String key) => state = {...state, key};
  void remove(String key) => state = {...state}..remove(key);
}

final _removedBookmarksProvider = NotifierProvider.autoDispose<_RemovedBookmarks, Set<String>>(_RemovedBookmarks.new);

/// ブックマークを外す (D-365)。一覧からはすぐ消し、失敗したら戻す。
Future<void> removeBookmark(WidgetRef ref, Post p) async {
  final session = ref.read(sessionForAccountProvider(p.account.key)) ?? ref.read(currentSnsSessionProvider);
  final action = bookmarkActionOf(session);
  final messenger = ref.read(rootMessengerKeyProvider).currentState;
  if (action == null) return;
  ref.read(_removedBookmarksProvider.notifier).add(p.key);
  try {
    await ref.read(timelineProvider(TimelineKind.home).notifier).perform(p, action, args: const {'forceUndo': true});
    messenger?.clearSnackBars();
    messenger?.showSnackBar(SnackBar(content: Text(appL10n.bookmarksRemoved)));
  } catch (e) {
    ref.read(_removedBookmarksProvider.notifier).remove(p.key);
    messenger?.showSnackBar(SnackBar(content: Text(appL10n.bookmarksRemoveFailed(e is StateError ? e.message : '$e'))));
  }
}

/// ブックマーク(サイドバー): Misskey ではお気に入り(i/favorites)をブックマークとして表示.
/// D-905: アカウントが 2 つ以上なら、リストと同じくアカウントごとのタブ。右下の ＋ で RASQ クリップを作る。
class BookmarksScreen extends ConsumerStatefulWidget {
  const BookmarksScreen({super.key});
  @override
  ConsumerState<BookmarksScreen> createState() => _BookmarksScreenState();
}

class _BookmarksScreenState extends ConsumerState<BookmarksScreen> {
  /// 2 カラム (D-925) の左で選んだアカウント。null = いまのアカウント。
  String? _picked;

  @override
  Widget build(BuildContext context) {
    final sessions = ref.watch(sessionsProvider).value?.sessions ?? const <AccountSession>[];
    final current = ref.watch(currentAccountProvider)?.key;
    String label(AccountSession s) => sessions.where((x) => x.account.handle == s.account.handle).length > 1 ? '${s.account}' : '@${s.account.handle}';
    final tabbed = sessions.length > 1;
    final calendar = IconButton(
      key: const ValueKey('bookmarks.devicePlans'),
      icon: RasqSkinIcon(Icons.calendar_month_outlined),
      tooltip: context.l10n.devicePlansTitle,
      onPressed: () => context.push(Routes.devicePlans),
    );
    final header = RasqPageHeader(
      title: context.l10n.bookmarksTitle,
      actions: [calendar],
      bottom: tabbed ? RasqTabs(key: const ValueKey('bookmarks.tabs'), items: [for (final s in sessions) RasqTabItem(label(s), id: s.account.key, chevron: false)], showChevron: false) : null,
    );
    final fab = FloatingActionButton(
      heroTag: 'fab.bookmarks',
      key: const ValueKey('bookmarks.createClip'),
      tooltip: context.l10n.bookmarksCreateRasqClip,
      shape: const CircleBorder(),
      onPressed: () => showCreateRasqClipSheet(context, ref),
      child: const Icon(Icons.add),
    );
    final Widget narrow;
    if (!tabbed) {
      narrow = Scaffold(appBar: header, body: const _BookmarksTab(accountKey: null), floatingActionButton: fab);
    } else {
      final initial = sessions.indexWhere((s) => s.account.key == current);
      narrow = DefaultTabController(
        key: ValueKey('bookmarks.tabs.${sessions.map((s) => s.account.key).join('|')}'),
        length: sessions.length,
        initialIndex: initial < 0 ? 0 : initial,
        child: Scaffold(
          appBar: header,
          body: TabBarView(children: [for (final s in sessions) _BookmarksTab(key: ValueKey('bookmarks.tab.${s.account.key}'), accountKey: s.account.key)]),
          floatingActionButton: fab,
        ),
      );
    }
    // 2 カラム (D-925): 左 = アカウントのタイル、右 = 選んだアカウントのブックマーク(右の見出しにはアカウントのタブを出さない)。
    final picked = sessions.where((s) => s.account.key == (_picked ?? current)).firstOrNull ?? sessions.firstOrNull;
    return RasqPagePanes(
      narrow: narrow,
      left: Scaffold(
        appBar: RasqPageHeader(title: context.l10n.bookmarksTitle, actions: [calendar]),
        body: ListView(padding: const EdgeInsets.symmetric(vertical: RasqSpacing.sm), children: [
          for (final s in sessions)
            RasqPaneTile(
              key: ValueKey('bookmarks.pane.${s.account.key}'),
              leading: RasqAvatar(imageUrl: s.avatarUrl, size: RasqSizes.avatarSm, fallbackLabel: s.displayName ?? s.account.handle),
              title: label(s),
              subtitle: s.account.kind.label,
              selected: s.account.key == picked?.account.key,
              onTap: () => setState(() => _picked = s.account.key),
            ),
        ]),
      ),
      right: Scaffold(
        appBar: RasqPageHeader(title: picked == null ? context.l10n.bookmarksTitle : label(picked), showBack: false),
        body: _BookmarksTab(key: ValueKey('bookmarks.pane.body.${picked?.account.key}'), accountKey: picked?.account.key),
        floatingActionButton: fab,
      ),
    );
  }
}

/// RASQ クリップを作る (D-905、ブックマークのページの ＋)。端末の RASQ クリップ(SNS を跨ぐ)。作ったら一覧に並ぶ。
/// 中身は RASQ リストの作成 / 編集と同じ (D-911)。端末のクリップは画像を持てないので、アイコン(Swing の柄から作る既定)は見本だけ出し、
/// 公開したときに送る(画像を変えるのは公開してから編集のページで)。
Future<void> showCreateRasqClipSheet(BuildContext context, WidgetRef ref) async {
  final manager = ref.read(overlayManagerProvider);
  final messenger = ref.read(rootMessengerKeyProvider).currentState;
  final l10n = context.l10n;
  final id = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
  final form = RasqCollectionFormController();
  // 既定のアイコン = 名前の頭文字 (D-927)。
  final unbind = bindInitialIcon(form.name, (png) => form.update(() => form.defaultIcon = (bytes: png, contentType: 'image/png')));
  try {
    final ok = await manager.showBottomSheet<bool>(
      id: 'bookmarks.createClip',
      title: l10n.bookmarksCreateRasqClip,
      confirmText: l10n.listsCreateConfirm,
      onConfirm: () => manager.close('bookmarks.createClip', result: true),
      builder: (_) => SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: RasqSpacing.lg),
        child: RasqCollectionForm(controller: form, kind: RasqCollectionKind.clip, keyPrefix: 'bookmarks.createClip', imagesNote: l10n.bookmarksClipImagesLater),
      ),
    );
    final name = form.name.text.trim();
    if (ok != true || name.isEmpty) return;
    final description = form.description.text.trim();
    await ref.read(hostClipsProvider.notifier).createClip(name, description: description.isEmpty ? null : description, id: id);
    messenger?.showSnackBar(SnackBar(content: Text(appL10n.bookmarksRasqClipCreated(name))));
  } catch (e) {
    messenger?.showSnackBar(SnackBar(content: Text('$e')));
  } finally {
    unbind();
    form.dispose();
  }
}

/// 1 つのアカウントのブックマーク(と、アカウントを跨ぐ ASTell / RASQ クリップ)。
class _BookmarksTab extends ConsumerWidget {
  const _BookmarksTab({super.key, required this.accountKey});

  /// null = いまのアカウント。
  final String? accountKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favs = ref.watch(favoritesForAccountProvider(accountKey));
    final session = accountKey == null ? ref.watch(currentSnsSessionProvider) : ref.watch(sessionForAccountProvider(accountKey));
    final actions = session?.actions ?? const <ActionDescriptor>[];
    final notifier = ref.read(timelineProvider(TimelineKind.home).notifier);
    final removed = ref.watch(_removedBookmarksProvider);
    final canRemove = bookmarkActionOf(session) != null;
    return favs.when(
        loading: () => const RasqLoading(),
        error: (e, _) => RasqErrorView(code: e is SnsApiException ? e.code : ErrorCode.internalServerError.copyWith(message: e is StateError ? e.message : '$e'), onRetry: () => ref.invalidate(favoritesForAccountProvider(accountKey)), retryLabel: context.l10n.bookmarksRetry),
        data: (all) {
          final posts = [for (final p in all) if (!removed.contains(p.key)) p];
          // 自分のための保存の置き場 (D-032 改): RASQ 横断クリップと非公開
          // ネイティブクリップはリスト欄ではなくここに並ぶ。
          final clips = ref.watch(bookmarkClipsProvider);
          // AsTell のブックマーク (D-160): タイルの帯(見てみる/戻る、通知)。
          final rooms = ref.watch(astellBookmarksProvider).value ?? const [];
          final scheme = Theme.of(context).colorScheme;
          if (posts.isEmpty && clips.isEmpty && rooms.isEmpty) {
            return canRemove
                ? RasqEmptyView(title: context.l10n.bookmarksEmptyTitle, hint: context.l10n.bookmarksEmptyHint)
                : RasqEmptyView(key: const ValueKey('bookmarks.noSns'), title: context.l10n.bookmarksEmptyTitle, hint: context.l10n.bookmarksEmptyNoSnsHint);
          }
          return RefreshIndicator(
            onRefresh: () async {
              await refreshAstellBookmarks(ref);
              ref.invalidate(favoritesForAccountProvider(accountKey));
              await ref.read(favoritesForAccountProvider(accountKey).future);
            },
            child: ListView(physics: const AlwaysScrollableScrollPhysics(), children: [
              if (rooms.isNotEmpty) ...[
                const RasqSectionHeader(title: 'ASTell', topMargin: 0),
                AstellTileStrip(rooms: rooms, tileBuilder: (r) => AstellRoomTile(room: r)),
              ],
              if (clips.isNotEmpty) ...[
                RasqSectionHeader(title: context.l10n.bookmarksClips, topMargin: rooms.isEmpty ? 0 : RasqSpacing.sectionMargin),
                for (final c in clips) ...[
                  RasqListTile(
                    title: c.name,
                    subtitle: [if (c.notesCount != null) context.l10n.bookmarksClipCount(c.notesCount!), if (c.isHost) context.l10n.bookmarksClipHost else context.l10n.bookmarksClipPrivate].join(context.l10n.bookmarksSeparator),
                    leading: Icon(c.isHost ? Icons.workspaces_outlined : Icons.lock_outline, color: scheme.onSurfaceVariant),
                    onTap: () => context.pushClip(c),
                  ),
                  const Divider(height: 1),
                ],
                if (posts.isNotEmpty) RasqSectionHeader(title: context.l10n.bookmarksFavorites),
              ],
              for (final p in posts) ...[
                if (canRemove)
                  // 左へスワイプか「ブックマークを外す」で外す (D-365)。
                  Dismissible(
                    key: ValueKey('bookmarks.post.${p.key}'),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      color: RasqColors.danger,
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.bookmark_remove_outlined, color: Colors.white), const SizedBox(width: 4), Text(context.l10n.bookmarksSwipeRemove, style: const TextStyle(color: Colors.white))]),
                    ),
                    onDismissed: (_) => removeBookmark(ref, p),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      PostRow(post: p, actions: actions, onAction: (a, {args = const {}}) => notifier.perform(p, a, args: args), onTap: () => context.pushPost(p)),
                      Wrap(alignment: WrapAlignment.end, children: [
                        if (postHasPlanDate(p))
                          TextButton.icon(
                            key: ValueKey('bookmarks.plan.${p.key}'),
                            onPressed: () => showPostDevicePlanEditor(context, ref, p),
                            icon: const Icon(Icons.event_outlined, size: 18),
                            label: Text(context.l10n.devicePlansAction),
                          ),
                        TextButton.icon(
                          key: ValueKey('bookmarks.remove.${p.id}'),
                          onPressed: () => removeBookmark(ref, p),
                          icon: const Icon(Icons.bookmark_remove_outlined, size: 18),
                          label: Text(context.l10n.bookmarksRemove),
                        ),
                      ]),
                    ]),
                  )
                else
                  PostRow(post: p, actions: actions, onAction: (a, {args = const {}}) => notifier.perform(p, a, args: args), onTap: () => context.pushPost(p)),
                const Divider(),
              ],
            ]),
          );
        },
      );
  }
}
