import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';
import 'package:url_launcher/url_launcher.dart';

import '../web/content_menu.dart' show ContentMenuArea;
import '../clips/index_toc.dart' show findIndexEntry;
import '../clips/virtual_index.dart';
import '../lists/list_member_picker.dart';
import '../lists/topic_toc.dart';
import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../backend/orgate_client.dart' show OrgateException, centralBaseUrlProvider;
import '../../backend/rasq_account_page_api.dart' show RasqAccountPost;
import '../../backend/rasq_collections_api.dart';
import '../../l10n/l10n.dart';
import '../../shell/headers.dart';
import '../../text/inline_spans.dart';
import '../profile/profile_image_flow.dart' show pickAndEditProfileImage, profileAvatarAspect, profileHeaderAspectOf;
import '../profile/rasq_profile_edit_screen.dart' show profileImageContentType;
import '../users/open_mention.dart';
import '../child_safe/child_gate.dart';
import '../child_safe/child_safe_collections.dart' show childSafeCollectionMeta;
import '../child_safe/child_safe_providers.dart' show childGateProvider;
import '../child_safe/child_safe_screens.dart' show ChildSafeBlockedView;
import '../clips/host_clips.dart';
import '../home/post_row.dart';
import '../home/timeline_providers.dart';
import '../profile/rasq_post_tile.dart' show RasqPostTileView;
import '../plugins/slot_plugins.dart' show rootMessengerKeyProvider;
import '../servers/server_info_tile.dart';
import 'rasq_collection_edit_screen.dart';
import 'rasq_collections.dart';
import 'rasq_list_picker.dart';
import '../settings/blocked_collections.dart';
import '../settings/blocked_collection_ui.dart';

/// RASQ リスト / 公開した RASQ クリップのページ (D-343/D-344)。`/rasq-collections/:ref`(id か共有コード)。
/// 開いたとき、見ている人に資格があれば(作った人 / 条件に合うフォロワー)Central がその人の AsTell のトークンで取り直してから返す。
/// タブ: リスト = 投稿 / メンバー / サーバー、クリップ = 投稿 / サーバー。サーバーのタブは、入っているインスタンスのサーバー情報タイル (D-345)。
class RasqCollectionScreen extends ConsumerWidget {
  const RasqCollectionScreen({super.key, required this.idOrCode});
  final String idOrCode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(rasqCollectionProvider(idOrCode));
    final title = detail.value?.collection.name ?? '';
    final l10n = context.l10n;
    return Scaffold(
      appBar: RasqPageHeader(
        title: title,
        actions: [
          // タイムラインに取り込む (D-347): リスト内の人の情報を取れるリストだけ。
          if (detail.value case final d? when d.collection.kind == RasqCollectionKind.list && d.canFetch)
            RasqIconButton(
              key: const ValueKey('rasqCollection.import'),
              icon: Icons.playlist_add,
              size: 20,
              tooltip: l10n.collectionsImportToTimeline,
              onPressed: () async {
                final manager = ref.read(overlayManagerProvider);
                final msg = await importRasqListToHome(ref, d.summary);
                ref.invalidate(rasqCollectionProvider(idOrCode));
                manager.showAlert(id: 'rasqCollection.import', title: l10n.collectionsImportToTimeline, message: msg, confirmText: 'OK');
              },
            ),
        ],
        onMore: detail.value == null ? null : () => _menu(context, ref, detail.value!),
      ),
      body: detail.when(
        loading: () => const RasqLoading(),
        error: (e, _) {
          if (e is OrgateException && e.code.code == '404') return RasqEmptyView(title: l10n.collectionsNotFound, hint: l10n.collectionsNotFoundHint);
          return RasqErrorView(code: ErrorCode.internalServerError.copyWith(message: _errorText(e)), onRetry: () => ref.invalidate(rasqCollectionProvider(idOrCode)), retryLabel: l10n.collectionsReload);
        },
        data: (d) {
          // ブロックしたリスト / クリップ (D-616): 中身は出さず、解除の口だけ。
          final blockedKey = blockedCollectionKey(blockedKindOfRasq(d.collection.kind), d.collection.id);
          if (ref.watch(blockedCollectionKeysProvider).contains(blockedKey)) return BlockedCollectionView(entryKey: blockedKey);
          // チャイルドセーフ (D-407、指摘 #26): 端末のクリップ / リストと同じく、止める例に近い中身(名前 + 説明 / 投稿)なら
          // 開かない(見出し / 話題の目次も出さない)。開くときも、見せない投稿は外す。
          final guarded = childSafeRasqCollection(ref.watch(childGateProvider), d);
          if (guarded == null) {
            return ChildSafeBlockedView(message: d.collection.kind == RasqCollectionKind.list ? l10n.collectionsBlockedList : l10n.collectionsBlockedClip);
          }
          return _Body(detail: guarded, idOrCode: idOrCode);
        },
      ),
    );
  }

  Future<void> _menu(BuildContext context, WidgetRef ref, RasqCollectionDetail d) async {
    final manager = ref.read(overlayManagerProvider);
    final api = ref.read(rasqCollectionsApiProvider);
    final messenger = ref.read(rootMessengerKeyProvider).currentState;
    final c = d.collection;
    final isList = c.kind == RasqCollectionKind.list;
    final l10n = context.l10n;
    final box = context.findRenderObject() as RenderBox?;
    final anchor = box == null ? const Rect.fromLTWH(0, 80, 1, 1) : Rect.fromLTWH(box.size.width - 48, 56, 40, 40);
    final pick = await manager.showDropdown<String>(id: 'rasqCollection.menu', anchor: anchor, items: [
      if (c.url != null) RasqDropdownItem(l10n.collectionsMenuCopyLink, 'copy'),
      if (d.eligible) RasqDropdownItem(l10n.collectionsMenuRefresh, 'refresh'),
      if (d.isOwner && isList) RasqDropdownItem(c.isPublic ? l10n.collectionsMenuMakePrivate : l10n.collectionsMenuMakePublic, 'visibility'),
      if (d.isOwner && isList) RasqDropdownItem(l10n.collectionsMenuRename, 'rename'),
      // 見出しの画像 (D-900、Central S-155)。入れ子にせず 1 段に並べる。
      if (d.isOwner) RasqDropdownItem(l10n.collectionsMenuChangeIcon, 'icon'),
      if (d.isOwner && c.iconUrl != null) RasqDropdownItem(l10n.collectionsMenuRemoveIcon, 'removeIcon'),
      if (d.isOwner) RasqDropdownItem(l10n.collectionsMenuChangeBanner, 'banner'),
      if (d.isOwner && c.bannerUrl != null) RasqDropdownItem(l10n.collectionsMenuRemoveBanner, 'removeBanner'),
      if (d.isOwner && isList) RasqDropdownItem(l10n.collectionsMenuDelete, 'delete', destructive: true),
      if (d.isOwner && !isList) RasqDropdownItem(l10n.collectionsMenuUnpublish, 'unpublish', destructive: true),
      // 入れられた側の脱退 (D-904、Central S-158): 自分(か連携した SNS のアカウント、自分の投稿)が入っていれば。
      if (!d.isOwner && rasqCollectionHasMe(ref, d)) RasqDropdownItem(isList ? l10n.collectionsMenuLeaveList : l10n.collectionsMenuLeaveClip, 'leave', destructive: true),
      // ブロック (D-616): 人のリスト / クリップ。
      if (!d.isOwner) RasqDropdownItem(l10n.settingsMuteBlockCollectionBlock, 'block', destructive: true),
    ]);
    if (pick == 'block' && context.mounted) {
      final nav = Navigator.of(context);
      return blockCollection(ref, BlockedCollection(kind: blockedKindOfRasq(c.kind), id: c.id, title: c.name), onBlocked: () => nav.maybePop());
    }
    if (pick == null || api == null) return;
    try {
      switch (pick) {
        case 'leave':
          if (!context.mounted) return;
          await leaveRasqCollection(context, ref, c);
          ref.invalidate(rasqCollectionProvider(idOrCode));
        case 'copy':
          await Clipboard.setData(ClipboardData(text: c.url!));
          messenger?.showSnackBar(SnackBar(content: Text(l10n.collectionsLinkCopied)));
        case 'icon' || 'banner':
          if (!context.mounted) return;
          final icon = pick == 'icon';
          final img = await pickAndEditProfileImage(ref, context, cropAspectRatio: icon ? profileAvatarAspect : profileHeaderAspectOf(null));
          if (img == null) return;
          await api.setImage(c.id, icon ? RasqCollectionImage.icon : RasqCollectionImage.banner, (bytes: img.bytes, contentType: profileImageContentType(img.name, img.mime)));
          ref.invalidate(rasqCollectionProvider(idOrCode));
          invalidateRasqCollections(ref);
        case 'removeIcon' || 'removeBanner':
          await api.setImage(c.id, pick == 'removeIcon' ? RasqCollectionImage.icon : RasqCollectionImage.banner, null);
          ref.invalidate(rasqCollectionProvider(idOrCode));
          invalidateRasqCollections(ref);
        case 'refresh':
          final r = await api.refresh(c.id);
          ref.invalidate(rasqCollectionProvider(idOrCode));
          messenger?.showSnackBar(SnackBar(content: Text(r.refresh == 'failed' ? l10n.collectionsRefreshFailed : l10n.collectionsRefreshed)));
        case 'visibility':
          await api.update(c.id, isPublic: !c.isPublic);
          ref.invalidate(rasqCollectionProvider(idOrCode));
          invalidateRasqCollections(ref);
        case 'rename':
          final name = TextEditingController(text: c.name);
          final desc = TextEditingController(text: c.description ?? '');
          final ok = await manager.showBottomSheet<bool>(
            id: 'rasqCollection.rename',
            title: l10n.collectionsRenameTitle,
            confirmText: l10n.collectionsSave,
            builder: (_) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextField(controller: name, maxLength: 60, decoration: InputDecoration(hintText: l10n.collectionsNameHint)),
                TextField(controller: desc, maxLength: 500, maxLines: 3, minLines: 1, decoration: InputDecoration(hintText: l10n.collectionsDescriptionHint)),
              ]),
            ),
          );
          if (ok == true && name.text.trim().isNotEmpty) {
            await api.update(c.id, name: name.text.trim(), description: desc.text.trim());
            ref.invalidate(rasqCollectionProvider(idOrCode));
            invalidateRasqCollections(ref);
          }
        case 'delete':
          final ok = await manager.showAlert(id: 'rasqCollection.delete', title: l10n.collectionsDeleteConfirmTitle(c.name), message: l10n.collectionsDeleteConfirmMessage, confirmText: l10n.collectionsDeleteButton, cancelText: l10n.collectionsCancel, destructive: true);
          if (!ok) return;
          await api.delete(c.id);
          invalidateRasqCollections(ref);
          if (context.mounted) context.pop();
        case 'unpublish':
          // 端末の RASQ クリップが元なら、その印も外す(クリップは端末に残る)。
          final host = (ref.read(hostClipsProvider).value ?? const <HostClip>[]).where((h) => h.remoteId == c.id).firstOrNull;
          if (host != null) {
            await ref.read(hostClipsProvider.notifier).unpublish(host.id);
          } else {
            await api.delete(c.id);
          }
          invalidateRasqCollections(ref);
          if (context.mounted) context.pop();
      }
    } catch (e) {
      messenger?.showSnackBar(SnackBar(content: Text(l10n.collectionsActionFailed(_errorText(e)))));
    }
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.detail, required this.idOrCode});
  final RasqCollectionDetail detail;
  final String idOrCode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = detail.collection;
    final isList = c.kind == RasqCollectionKind.list;
    final sessions = ref.watch(sessionsProvider).value?.sessions ?? const <AccountSession>[];
    // サーバーのタブ (D-903): リストは入っている人のサーバー(`user@host` の host)、クリップは投稿のサーバー。RASQ / Bluesky は出さない。
    final hosts = <String>{
      for (final h in isList ? [for (final i in detail.items) ?i.homeHost] : c.instances)
        if (h != 'bsky.social' && h != 'bsky.app' && h != rasqItemKind && h.isNotEmpty) h,
    }.toList();
    final l10n = context.l10n;
    final tabs = [l10n.collectionsTabPosts, if (isList) l10n.collectionsTabTopics, if (isList) l10n.collectionsTabMembers, if (hosts.isNotEmpty) l10n.collectionsTabServers];
    // 話題の目次 (D-368): 投稿を話題ごとに区切る。投稿は RASQ 側の key で引く(見るアカウントで key が変わるため)。
    final topicScope = 'rasq:${c.id}';
    final byKey = <String, Post>{};
    final rasqKeyOf = <String, String>{};
    if (isList) {
      for (final p in detail.posts) {
        final post = p.toPost(detail.memberOf(p.memberKey));
        byKey[post.key] = post;
        rasqKeyOf[post.key] = p.key;
      }
    }
    final topics = isList ? indexForListTimeline(byKey.values.toList()) : const <IndexEntry>[];
    final selected = findIndexEntry(topics, ref.watch(listTopicSelectionProvider(topicScope)));
    final visibleKeys = selected == null ? null : {for (final k in selected.postKeys) ?rasqKeyOf[k]};
    return RasqCollapsibleTabScaffold(
      header: RasqCollectionProfileHeader(detail: detail, idOrCode: idOrCode),
      tabs: RasqTabs(items: [for (final t in tabs) RasqTabItem(t, chevron: false)]),
      tabViews: [
        RefreshIndicator(
          onRefresh: () => ref.refresh(rasqCollectionProvider(idOrCode).future),
          child: isList
              ? Column(children: [
                  ListTopicFilterBar(scope: topicScope, entry: selected),
                  Expanded(child: _ListPosts(detail: detail, sessions: sessions, only: visibleKeys)),
                ])
              : _ClipPosts(detail: detail, sessions: sessions),
        ),
        if (isList) ListTopicsTab(scope: topicScope, entries: topics, posts: byKey, postsTabIndex: 0),
        if (isList) _Members(detail: detail, idOrCode: idOrCode, sessions: sessions),
        if (hosts.isNotEmpty)
          ListView(padding: const EdgeInsets.all(RasqSpacing.page), children: [
            for (final h in hosts) Padding(padding: const EdgeInsets.only(bottom: RasqSpacing.sm), child: ServerInfoTile(host: h)),
          ]),
      ],
    );
  }
}

class RasqCollectionProfileHeader extends ConsumerWidget {
  const RasqCollectionProfileHeader({super.key, required this.detail, required this.idOrCode});
  final RasqCollectionDetail detail;
  final String idOrCode;

  static const bannerHeight = 120.0;
  static const iconSize = 72.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final c = detail.collection;
    final isList = c.kind == RasqCollectionKind.list;
    final refreshed = c.refreshedAt;
    final l10n = context.l10n;
    final muted = RasqTypography.bodySmall.copyWith(color: scheme.onSurfaceVariant);
    final status = switch (detail.refresh) {
      'done' => l10n.collectionsStatusRefreshedOnView,
      'failed' => l10n.collectionsStatusRefreshFailed,
      _ when detail.eligible => null,
      _ when detail.following => l10n.collectionsStatusFollowingHint,
      _ => null,
    };
    final kindIcon = isList ? Icons.people_alt_outlined : Icons.workspaces_outlined;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // アイコンはバナーの下に少しはみ出す。押せる範囲が Stack の中だけなので、Stack をアイコンの下まで広げる(アカウントページと同じ)。
      Stack(clipBehavior: Clip.none, children: [
        const SizedBox(height: bannerHeight + iconSize / 2 - 4, width: double.infinity),
        SizedBox(
          height: bannerHeight,
          width: double.infinity,
          child: c.bannerUrl == null
              ? ColoredBox(key: const ValueKey('rasqCollection.banner.empty'), color: scheme.surfaceContainerHighest)
              : InkWell(
                  key: const ValueKey('rasqCollection.banner'),
                  onTap: () => context.openImage(c.bannerUrl!, title: c.name),
                  child: Image.network(webHtmlElementStrategy: rasqWebImageStrategy, c.bannerUrl.toString(), fit: BoxFit.cover, errorBuilder: (_, _, _) => ColoredBox(color: scheme.surfaceContainerHighest)),
                ),
        ),
        Positioned(
          left: RasqSpacing.page,
          bottom: 0,
          child: DecoratedBox(
            // コレクションのアイコンは角丸の四角(人のアイコンの丸と見分ける)。
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(iconSize * 0.2 + 3), border: Border.all(color: scheme.surface, width: 3)),
            child: c.iconUrl == null
                ? Container(
                    key: const ValueKey('rasqCollection.icon.empty'),
                    width: iconSize,
                    height: iconSize,
                    decoration: BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(iconSize * 0.2)),
                    child: Icon(kindIcon, size: 32, color: scheme.onPrimaryContainer),
                  )
                : RasqAvatar(
                    key: const ValueKey('rasqCollection.icon'),
                    imageUrl: c.iconUrl,
                    size: iconSize,
                    rounded: true,
                    fallbackLabel: c.name,
                    onTap: () => context.openImage(c.iconUrl!, title: c.name),
                  ),
          ),
        ),
      ]),
      const SizedBox(height: 8),
      Padding(
        padding: const EdgeInsets.fromLTRB(RasqSpacing.page, 0, RasqSpacing.page, RasqSpacing.sm),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c.name, key: const ValueKey('rasqCollection.name'), style: RasqTypography.title),
                const SizedBox(height: 2),
                Row(children: [
                  Icon(kindIcon, size: 14, color: RasqColors.sub),
                  const SizedBox(width: RasqSpacing.xs),
                  Text(isList ? l10n.collectionsKindList : l10n.collectionsKindClip, style: RasqTypography.caption.copyWith(color: RasqColors.sub, fontWeight: FontWeight.w700)),
                  if (!c.isPublic) ...[
                    const SizedBox(width: RasqSpacing.xs),
                    Icon(Icons.lock_outline, size: 12, color: scheme.onSurfaceVariant),
                    Text(l10n.collectionsPrivate, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
                  ],
                ]),
              ]),
            ),
            // 「フォロー」/「編集」(D-903): 作った人は編集のページ(プロフィールの編集と同じ並び)。
            if (detail.isOwner)
              ...[
                const SizedBox(width: RasqSpacing.sm),
                OutlinedButton(
                  key: const ValueKey('rasqCollection.edit'),
                  onPressed: () async {
                    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => RasqCollectionEditScreen(collection: c)));
                    if (saved == true) ref.invalidate(rasqCollectionProvider(idOrCode));
                  },
                  child: Text(l10n.collectionsEdit),
                ),
              ]
            else if (c.isPublic)
              ...[const SizedBox(width: RasqSpacing.sm), _FollowButton(detail: detail, idOrCode: idOrCode)],
          ]),
          const SizedBox(height: RasqSpacing.sm),
          // 作った人(タップでその人の RASQ アカウントのページ)。
          InkWell(
            key: const ValueKey('rasqCollection.owner'),
            onTap: () => context.pushRasqAccount(c.owner.handle),
            child: Row(children: [
              RasqAvatar(imageUrl: c.owner.avatarUrl, size: 22, fallbackLabel: c.owner.displayName),
              const SizedBox(width: RasqSpacing.xs),
              Flexible(child: Text(c.owner.displayName, style: RasqTypography.bodySmall.copyWith(fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis)),
              const SizedBox(width: RasqSpacing.xs),
              Flexible(child: Text('@${c.owner.handle}', style: muted, maxLines: 1, overflow: TextOverflow.ellipsis)),
              const SizedBox(width: 4),
              const RasqBrandIcon(size: 12),
            ]),
          ),
          if (c.description != null)
            Padding(
              padding: const EdgeInsets.only(top: RasqSpacing.sm),
              child: SelectionArea(
                child: ContentMenuArea(child: RasqRichText(
                  // 説明のリンク・@メンション・#タグ(アカウントページの自己紹介と同じ)。`@name` は RASQ アカウント。
                  InlineSpans.parse(
                    c.description!,
                    emojis: ref.watch(emojiCacheProvider),
                    onLink: (u) => launchUrl(u, mode: LaunchMode.externalApplication),
                    onMention: (handle, host) => host == null
                        ? context.pushRasqAccount(handle)
                        : openMention(context, ref, handle: handle, host: host, account: ref.read(currentAccountProvider)?.key),
                    onHashtag: (t) => context.pushTrend(t),
                  ),
                  key: const ValueKey('rasqCollection.description'),
                )),
              ),
            ),
          const SizedBox(height: RasqSpacing.sm),
          Wrap(key: const ValueKey('rasqCollection.meta'), spacing: 14, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            _Meta(isList ? Icons.group_outlined : Icons.article_outlined, isList ? l10n.collectionsMemberCount(c.itemCount) : l10n.collectionsItemCount(c.itemCount)),
            _Meta(Icons.favorite_border, l10n.collectionsFollowerCount(c.followerCount)),
            if (c.createdAt != null) _Meta(Icons.calendar_today_outlined, l10n.collectionsCreatedOn(RasqDateFormat.yearMonth(c.createdAt!))),
            if (refreshed != null) _Meta(Icons.update, l10n.collectionsUpdatedAgo(_ago(refreshed))),
          ]),
          if (status != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(status, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant))),
        ]),
      ),
    ]);
  }
}

class _Meta extends StatelessWidget {
  const _Meta(this.icon, this.text);
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 14, color: c), const SizedBox(width: 3), Text(text, style: RasqTypography.bodySmall.copyWith(color: c))]);
  }
}

class _FollowButton extends ConsumerStatefulWidget {
  const _FollowButton({required this.detail, required this.idOrCode});
  final RasqCollectionDetail detail;
  final String idOrCode;
  @override
  ConsumerState<_FollowButton> createState() => _FollowButtonState();
}

class _FollowButtonState extends ConsumerState<_FollowButton> {
  bool _busy = false;
  @override
  Widget build(BuildContext context) {
    final following = widget.detail.following;
    final hasAccount = ref.watch(hasRasqAccountProvider);
    final onPressed = !hasAccount || _busy
        ? null
        : () async {
            setState(() => _busy = true);
            try {
              await ref.read(rasqCollectionsApiProvider)!.follow(widget.detail.collection.id, on: !following);
              ref.invalidate(rasqCollectionProvider(widget.idOrCode));
              ref.invalidate(followingRasqCollectionsProvider);
            } catch (e) {
              ref.read(rootMessengerKeyProvider).currentState?.showSnackBar(SnackBar(content: Text(appL10n.collectionsActionFailed(_errorText(e)))));
            } finally {
              if (mounted) setState(() => _busy = false);
            }
          };
    return following
        ? OutlinedButton(key: const ValueKey('rasqCollection.follow'), onPressed: onPressed, child: Text(context.l10n.collectionsFollowing))
        : FilledButton(key: const ValueKey('rasqCollection.follow'), onPressed: onPressed, child: Text(context.l10n.collectionsFollow));
  }
}

/// 見ている人の、同じ種類・同じサーバーのアカウント(あれば、そのセッションでリアクションなどができる)。Bluesky は種類だけ (D-423)。
AccountSession? _viewerFor(List<AccountSession> sessions, String kind, String instance) => sessionServing(sessions, kind, instance);

class _ListPosts extends StatelessWidget {
  const _ListPosts({required this.detail, required this.sessions, this.only});
  final RasqCollectionDetail detail;
  final List<AccountSession> sessions;

  /// 話題の目次で選んだ話題の投稿(RASQ 側の key)。null = すべて。
  final Set<String>? only;

  @override
  Widget build(BuildContext context) {
    if (detail.posts.isEmpty) {
      return ListView(physics: const AlwaysScrollableScrollPhysics(), children: [
        RasqEmptyView(title: context.l10n.collectionsNoPostsYet, hint: detail.items.isEmpty ? context.l10n.collectionsNoPostsHintEmpty : context.l10n.collectionsNoPostsHintCollecting),
      ]);
    }
    final posts = only == null ? detail.posts : [for (final p in detail.posts) if (only!.contains(p.key)) p];
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: posts.length,
      separatorBuilder: (_, _) => const Divider(),
      itemBuilder: (_, i) {
        final p = posts[i];
        final member = detail.memberOf(p.memberKey);
        // RASQ アカウントのメンバーの投稿 (D-903): RASQ のタイルで。
        if (p.memberKey.startsWith('$rasqItemKind:')) return _RasqRow(key: ValueKey('rasqCollection.post.${p.key}'), wire: p.wire);
        return _SnsPostRow(key: ValueKey('rasqCollection.post.${p.key}'), kind: member?.kind ?? p.memberKey.split(':').first, instance: member?.instance ?? '', postFor: (viewer) => p.toPost(member, viewer: viewer), sessions: sessions);
      },
    );
  }
}

class _ClipPosts extends StatelessWidget {
  const _ClipPosts({required this.detail, required this.sessions});
  final RasqCollectionDetail detail;
  final List<AccountSession> sessions;

  @override
  Widget build(BuildContext context) {
    if (detail.items.isEmpty) {
      return ListView(physics: const AlwaysScrollableScrollPhysics(), children: [RasqEmptyView(title: context.l10n.collectionsClipEmpty)]);
    }
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: detail.items.length,
      separatorBuilder: (_, _) => const Divider(),
      itemBuilder: (context, i) {
        final item = detail.items[i];
        if (item.state == RasqItemState.ok && item.snapshot != null && item.isRasq) return _RasqRow(key: ValueKey('rasqCollection.item.${item.key}'), wire: item.snapshot!);
        if (item.state == RasqItemState.ok && item.snapshot != null) {
          return _SnsPostRow(key: ValueKey('rasqCollection.item.${item.key}'), kind: item.kind, instance: item.instance, postFor: (viewer) => item.post(viewer: viewer)!, sessions: sessions);
        }
        final scheme = Theme.of(context).colorScheme;
        return Padding(
          key: ValueKey('rasqCollection.item.${item.key}'),
          padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page, vertical: RasqSpacing.md),
          child: Row(children: [
            Icon(item.state == RasqItemState.gone ? Icons.block : Icons.hourglass_empty, size: 16, color: scheme.onSurfaceVariant),
            const SizedBox(width: RasqSpacing.xs),
            Expanded(
              child: Text(
                item.state == RasqItemState.gone ? context.l10n.collectionsItemGone : context.l10n.collectionsItemChecking,
                style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
          ]),
        );
      },
    );
  }
}

/// RASQ の投稿の行 (D-903): RASQ アカウントのメンバーの投稿 / クリップに入れた RASQ の投稿。TL の「RASQ の投稿」と同じタイル。
class _RasqRow extends ConsumerWidget {
  const _RasqRow({super.key, required this.wire});
  final Map<String, Object?> wire;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final post = RasqAccountPost.fromJson(wire);
    return RasqPostTileView(post: post, onChanged: () {}, onOpen: () => context.pushPost(post.toPost(central: ref.read(centralBaseUrlProvider))));
  }
}

/// SNS の投稿の行。アカウントページの SNS の投稿 (S-027) と同じ扱い: 同じサーバーのアカウントを持っていれば操作できる、無ければ読むだけ。
class _SnsPostRow extends ConsumerWidget {
  const _SnsPostRow({super.key, required this.kind, required this.instance, required this.postFor, required this.sessions});
  final String kind;
  final String instance;

  /// 投稿を組む(見ている人の同じサーバーのアカウントを渡すと、そのアカウントの投稿として)。
  final Post Function(AccountId? viewer) postFor;
  final List<AccountSession> sessions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mine = _viewerFor(sessions, kind, instance);
    final p = postFor(mine?.account);
    final session = mine == null ? null : ref.watch(sessionForAccountProvider(mine.account.key));
    return PostRow(
      post: p,
      actions: session?.actions ?? const [],
      onAction: (a, {args = const {}}) => ref.read(timelineProvider(TimelineKind.home).notifier).perform(p, a, args: args),
      // その SNS のアカウントが無ければ、アイコン / 名前もブラウザで (D-469。アプリ内のページは現在のアカウントで引いて「存在しない」になる)。
      onAuthorTap: mine != null
          ? null
          : () {
              final url = snsProfileUrlOf(p.author);
              if (url != null) launchUrl(url, mode: LaunchMode.externalApplication);
            },
      onTap: mine != null
          ? () => context.pushPost(p)
          : () {
              final url = p.url;
              if (url != null) launchUrl(url, mode: LaunchMode.externalApplication);
            },
    );
  }
}

class _Members extends ConsumerWidget {
  const _Members({required this.detail, required this.idOrCode, required this.sessions});
  final RasqCollectionDetail detail;
  final String idOrCode;
  final List<AccountSession> sessions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // メンバーを追加 (D-366): SNS / RASQ のフォロー中と検索から(作った人だけ)。いまの SNS アカウントから見た人で入れる。
    final l10n = context.l10n;
    final add = detail.isOwner
        ? Padding(
            padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, RasqSpacing.xs),
            child: OutlinedButton.icon(
              key: const ValueKey('rasqCollection.members.add'),
              icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
              label: Text(l10n.collectionsAddMembers),
              onPressed: () async {
                final api = ref.read(rasqCollectionsApiProvider);
                final session = ref.read(currentSnsSessionProvider);
                if (api == null || session == null) return;
                try {
                  final n = await showListMemberPicker(ref, session: session, target: RasqListMemberTarget(api, detail.collection.id, detail.items));
                  if (n == null) return;
                  ref.invalidate(rasqCollectionProvider(idOrCode));
                  ref.invalidate(myRasqCollectionsProvider(RasqCollectionKind.list));
                  ref.read(rootMessengerKeyProvider).currentState?..clearSnackBars()..showSnackBar(SnackBar(content: Text(l10n.collectionsMembersAdded(n))));
                } catch (e) {
                  ref.read(rootMessengerKeyProvider).currentState?.showSnackBar(SnackBar(content: Text(l10n.collectionsAddFailed(_errorText(e)))));
                }
              },
            ),
          )
        : null;
    if (detail.items.isEmpty) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ?add,
        Expanded(child: RasqEmptyView(title: l10n.collectionsNoMembers, hint: detail.isOwner ? l10n.collectionsNoMembersHint : null)),
      ]);
    }
    return ListView(children: [
      ?add,
      for (final m in detail.items)
        RasqListTile(
          key: ValueKey('rasqCollection.member.${m.key}'),
          title: m.user.displayName,
          subtitle: m.isRasq ? 'RASQ @${m.handle ?? ''}' : l10n.collectionsMemberSubtitle(m.handle ?? m.user.account.handle, m.kind),
          leading: RasqAvatar(imageUrl: m.user.avatarUrl, size: 36, fallbackLabel: m.user.displayName),
          chevron: !detail.isOwner,
          trailing: detail.isOwner
              ? IconButton(
                  key: ValueKey('rasqCollection.member.remove.${m.key}'),
                  icon: const Icon(Icons.close, size: 18),
                  tooltip: l10n.collectionsRemoveFromListTooltip,
                  onPressed: () async {
                    final api = ref.read(rasqCollectionsApiProvider);
                    if (api == null) return;
                    try {
                      await removeRasqListMember(api, detail.collection.id, m.key);
                      ref.invalidate(rasqCollectionProvider(idOrCode));
                      ref.invalidate(myRasqCollectionsProvider(RasqCollectionKind.list));
                    } catch (e) {
                      ref.read(rootMessengerKeyProvider).currentState?.showSnackBar(SnackBar(content: Text(l10n.collectionsRemoveFailed(_errorText(e)))));
                    }
                  },
                )
              : null,
          onTap: () {
            if (m.isRasq) {
              context.pushRasqAccount(m.handle ?? m.refId);
              return;
            }
            final mine = _viewerFor(sessions, m.kind, m.instance);
            if (mine != null) {
              // ユーザーページはこのアカウントのセッションで開く (D-155: initial のアカウントで展開)。id はそのサーバーのもの。
              context.pushUser(UserSummary(id: m.refId, account: mine.account, displayName: m.user.displayName, avatarUrl: m.user.avatarUrl));
            } else if (m.user.account.instance.isNotEmpty) {
              launchUrl(Uri.https(m.user.account.instance, '/@${m.user.account.handle}'), mode: LaunchMode.externalApplication);
            }
          },
        ),
    ]);
  }
}

String _ago(DateTime t) {
  final d = DateTime.now().difference(t);
  final l = rasqDesignL10n;
  if (d.inMinutes < 1) return l.designTimeJustNow;
  if (d.inHours < 1) return l.designTimeMinutesAgo(d.inMinutes);
  if (d.inDays < 1) return l.designTimeHoursAgo(d.inHours);
  return l.designTimeDaysAgo(d.inDays);
}

/// 利用者に見せるエラーの文。[StateError] は「Bad state: 」を付けずに中身だけ。
String _errorText(Object e) => e is StateError ? e.message : '$e';

/// RASQ リスト / クリップの詳細を、いまの保護者の表示制限に合わせる (D-407、指摘 #26)。中身(名前 + 説明 + 投稿の本文)が
/// 止める例に近ければ null(開かない)。そうでなければ、見せない投稿 / 項目を外した詳細。見守り中でなければそのまま。
RasqCollectionDetail? childSafeRasqCollection(ChildGate gate, RasqCollectionDetail d) {
  if (!gate.supervised) return d;
  final c = d.collection;
  final postOf = {for (final p in d.posts) p.key: p.toPost(null)};
  // クリップの項目は投稿のスナップショット(リストの項目は人なので、投稿としては読まない)。
  final itemPostOf = c.kind == RasqCollectionKind.list ? const <String, Post>{} : {for (final i in d.items) i.key: ?_itemPost(i)};
  final bodies = [for (final p in [...postOf.values, ...itemPostOf.values]) '${p.body} ${p.quote?.body ?? ''}'];
  if (gate.collectionHidden(childSafeCollectionMeta(c.name, c.description), bodies)) return null;
  return RasqCollectionDetail(
    collection: c,
    items: [for (final i in d.items) if (itemPostOf[i.key] == null || !gate.postHidden(itemPostOf[i.key]!)) i],
    posts: [for (final p in d.posts) if (!gate.postHidden(postOf[p.key]!)) p],
    isOwner: d.isOwner,
    following: d.following,
    eligible: d.eligible,
    canFetch: d.canFetch,
    refresh: d.refresh,
  );
}

Post? _itemPost(RasqCollectionItem i) {
  try {
    return i.post();
  } catch (_) {
    return null;
  }
}
