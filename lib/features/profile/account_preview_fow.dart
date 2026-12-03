import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

import '../../app/providers.dart' show overlayManagerProvider;
import '../../backend/rasq_account_page_api.dart';
import '../../backend/server_info_api.dart' show serverInfoProvider;
import '../../l10n/l10n.dart';
import '../../session/session_providers.dart' show usableSessionsProvider;
import '../users/user_providers.dart' show userProfileProvider;
import '../web/tile_link.dart';
import 'rasq_links_on_sns_profile.dart' show mergeSnsTiles, snsKindOfHost;
import 'sns_tile_metadata.dart';

/// アイコンの長押しのアカウントのプレビュー (D-776、ユーザー指定 2026-11-30「投稿など(右に表示名やアカウント ID などがついている
/// 系)のアイコン画像長押しで RASQ アカウント / 他の SNS アカウントのアイコンプレビュー(RASQ で表示設定した / ユーザーの概要欄に
/// 書いてある場合。下にサーバーアイコン & 名も出す)」): アイコンにつながった FOW に、その人の RASQ アカウント(公開ページに
/// つないで出しているもの)と、ほかの SNS のアカウント(RASQ でつないだもの・自己紹介 / 追加情報に書いてあるもの)を、大きい
/// アイコン + 名前 + ハンドル + サーバーのアイコンと名前で並べる。押すとそのアカウントへ。
Future<void> showAccountPreview(
  WidgetRef ref,
  UserSummary user, {
  required Rect anchor,
  String? account,
  int column = 0,
}) {
  final manager = ref.read(overlayManagerProvider);
  return manager.showFow<void>(
    id: 'accountPreview',
    spec: FowSpec(
      title: ref.context.l10n.profilePageAccountPreview(
        user.displayName.isEmpty ? user.handle : user.displayName,
      ),
      cancelText: MaterialLocalizations.of(ref.context).closeButtonTooltip,
      columnIndex: column,
      anchor: anchor,
      tether: FowTether(
        anchorChild: RasqAvatar(
          imageUrl: user.avatarUrl,
          size: 28,
          fallbackLabel: user.displayName,
        ),
        width: 420,
        fitContent: true,
      ),
      initialHeightFactor: 0.4,
    ),
    builder: (ctx, _) => AccountPreviewBody(
      user: user,
      account: account,
      navigationContext: ref.context,
    ),
  );
}

/// プレビューの中身。
class AccountPreviewBody extends ConsumerWidget {
  const AccountPreviewBody({
    super.key,
    required this.user,
    this.account,
    this.navigationContext,
  });
  final UserSummary user;
  final String? account;
  final BuildContext? navigationContext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final profile = ref.watch(
      userProfileProvider((id: user.id, account: account)),
    );
    final hasApi = ref.watch(rasqAccountPageApiProvider) != null;
    final owner = hasApi
        ? ref.watch(rasqSnsOwnerProvider(user.account.key))
        : const AsyncData<RasqSnsOwner?>(null);
    final p = profile.value;
    final written = p == null
        ? const <RasqSnsTile>[]
        : snsTilesInText(
            [
              p.description ?? '',
              for (final f in p.fields) '${f.name} ${f.value}',
              if (p.url != null) p.url.toString(),
            ],
            viewing: user.account,
            kindOf: snsKindOfHost(ref.watch(usableSessionsProvider)),
          );
    final o = owner.value;
    final linked = o == null
        ? const <RasqSnsTile>[]
        : [
            for (final t in o.snsAccounts)
              if (!(t.instance.toLowerCase() ==
                      user.account.instance.toLowerCase() &&
                  t.handle.toLowerCase() == user.account.handle.toLowerCase()))
                t,
          ];
    final tiles = mergeSnsTiles(linked, written);
    final loading = profile.isLoading || owner.isLoading;
    final server = ref.watch(serverInfoProvider(user.account.instance)).value;
    final avatar = p?.summary.avatarUrl ?? user.avatarUrl;
    final origin = navigationContext ?? context;
    final manager = ref.read(overlayManagerProvider);
    void closePreview() {
      if (navigationContext != null) manager.close('accountPreview');
    }

    final cards = <Widget>[
      if (avatar != null || server?.iconUrl != null)
        _Card(
          key: const ValueKey('accountPreview.current'),
          avatar: avatar,
          label: user.displayName.isEmpty ? user.handle : user.displayName,
          handle: user.handle,
          serverIcon: server?.iconUrl,
          serverName: server?.name ?? user.account.instance,
        ),
      if (o != null)
        _Card(
          key: const ValueKey('accountPreview.rasq'),
          avatar: o.account.avatarUrl,
          label: o.account.label,
          handle: o.account.handle,
          server: const RasqBrandIcon(size: 14),
          serverName: 'RASQ',
          onTap: () {
            final link = TileLink.rasqAccount(ref, o.account.handle);
            closePreview();
            if (origin.mounted) link.open(origin);
          },
          onLongPress: (anchor) =>
              TileLink.rasqAccount(ref, o.account.handle).choose(
                anchor,
                navigationContext: origin,
                ownerId: navigationContext == null ? null : 'accountPreview',
                beforeOpen: closePreview,
              ),
        ),
      for (final t in tiles)
        Consumer(builder: (context, tileRef, _) {
          final server = t.serverIconUrl == null || (t.serverName?.trim().isEmpty ?? true) ? watchSnsTileServer(tileRef, t) : null;
          final avatar = t.avatarUrl ?? tileRef.watch(snsTileAvatarProvider(
            (kind: t.kind, host: t.instance, handle: t.handle),
          )).value;
          return _Card(
            key: ValueKey('accountPreview.tile.${t.key}'),
            avatar: avatar,
            label: t.label,
            handle: t.handle,
            serverIcon: t.serverIconUrl ?? server?.iconUrl,
            serverName: snsTileServerName(t, server),
            onTap: () {
              closePreview();
              if (origin.mounted) TileLink.account(t).open(origin);
            },
            onLongPress: (anchor) => TileLink.account(t).choose(
              anchor,
              navigationContext: origin,
              ownerId: navigationContext == null ? null : 'accountPreview',
              beforeOpen: closePreview,
            ),
          );
        }),
    ];
    return Material(
      type: MaterialType.transparency,
      child: Padding(
        key: const ValueKey('accountPreview.body'),
        padding: const EdgeInsets.fromLTRB(
          RasqSpacing.sm,
          RasqSpacing.xs,
          RasqSpacing.sm,
          RasqSpacing.md,
        ),
        child: cards.isEmpty
            ? (loading
                  ? const Padding(
                      padding: EdgeInsets.all(RasqSpacing.md),
                      child: Center(child: RasqLoading()),
                    )
                  : Padding(
                      padding: const EdgeInsets.all(RasqSpacing.md),
                      child: Text(
                        l.profilePageAccountPreviewEmpty,
                        key: const ValueKey('accountPreview.empty'),
                        style: RasqTypography.bodySmall.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ))
            : SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final c in cards)
                      Padding(
                        padding: const EdgeInsets.only(right: RasqSpacing.sm),
                        child: c,
                      ),
                    if (loading)
                      const Padding(
                        padding: EdgeInsets.only(top: 24),
                        child: SizedBox(
                          width: 24,
                          height: 24,
                          child: RasqLoading(),
                        ),
                      ),
                  ],
                ),
              ),
      ),
    );
  }
}

/// 1 つのアカウント: 大きいアイコン、名前、@ハンドル、サーバーのアイコンと名前。
class _Card extends ConsumerWidget {
  const _Card({
    super.key,
    required this.avatar,
    required this.label,
    required this.handle,
    this.server,
    this.serverIcon,
    required this.serverName,
    this.onTap,
    this.onLongPress,
  });
  final Uri? avatar;
  final String label;
  final String handle;
  final Widget? server;
  final Uri? serverIcon;
  final String serverName;
  final VoidCallback? onTap;
  final ValueChanged<BuildContext>? onLongPress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      onLongPress: onLongPress == null ? null : () => onLongPress!(context),
      child: SizedBox(
        width: 96,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _imageControl(
                context,
                ref,
                avatar,
                label,
                'user',
                RasqAvatar(imageUrl: avatar, size: 64, fallbackLabel: label),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                style: RasqTypography.bodySmall.copyWith(
                  fontWeight: FontWeight.w700,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                '@$handle',
                style: RasqTypography.caption.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              _imageControl(
                context,
                ref,
                serverIcon,
                serverName,
                'server',
                Padding(
                  padding: EdgeInsets.symmetric(
                    vertical: serverIcon == null ? 0 : 6,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      server ??
                          (serverIcon == null
                              ? Icon(
                                  Icons.dns_outlined,
                                  size: 14,
                                  color: scheme.onSurfaceVariant,
                                )
                              : ClipRRect(
                                  borderRadius: BorderRadius.circular(3),
                                  child: Image.network(
                                    serverIcon.toString(),
                                    width: 14,
                                    height: 14,
                                    fit: BoxFit.cover,
                                    webHtmlElementStrategy:
                                        rasqWebImageStrategy,
                                    errorBuilder: (_, _, _) => const Icon(
                                      Icons.dns_outlined,
                                      size: 14,
                                    ),
                                  ),
                                )),
                      const SizedBox(width: 3),
                      Flexible(
                        child: Text(
                          serverName,
                          style: RasqTypography.caption.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontSize: 10,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget _imageControl(
  BuildContext context,
  WidgetRef ref,
  Uri? url,
  String title,
  String kind,
  Widget child,
) {
  if (url == null) return child;
  void preview() {
    ref
        .read(overlayManagerProvider)
        .showFow<void>(
          id: 'accountPreview.image',
          ownerId: 'accountPreview',
          spec: FowSpec(
            title: title,
            cancelText: MaterialLocalizations.of(context).closeButtonTooltip,
            maxWidth: 400,
            initialHeightFactor: 0.57,
          ),
          builder: (_, _) => InteractiveViewer(
            child: Center(
              child: Image.network(
                url.toString(),
                fit: BoxFit.contain,
                webHtmlElementStrategy: rasqWebImageStrategy,
                errorBuilder: (_, _, _) =>
                    const Icon(Icons.broken_image_outlined, size: 48),
              ),
            ),
          ),
        );
  }

  return InkWell(
    key: ValueKey('accountPreview.image.$kind.$title'),
    onTap: preview,
    onLongPress: preview,
    child: child,
  );
}
