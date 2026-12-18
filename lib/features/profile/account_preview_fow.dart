import 'package:flutter/foundation.dart' show Uint8List;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

import '../../app/providers.dart' show overlayManagerProvider;
import '../../app/router.dart' show Routes;
import '../../backend/rasq_account_page_api.dart';
import '../../backend/server_info_api.dart' show serverInfoProvider;
import '../../l10n/l10n.dart';
import '../../session/session_providers.dart' show usableSessionsProvider;
import '../../text/inline_spans.dart' show InlineSpans;
import '../home/material_icons.dart' show materialIconByName;
import '../plugins/slot_plugins.dart' show SlotActionDecl, SlotPlugin, rootMessengerKeyProvider, slotPluginsProvider;
import '../users/user_providers.dart' show userProfileProvider;
import '../web/tile_link.dart';
import 'rasq_links_on_sns_profile.dart' show profileAccountTiles, snsKindOfHost;
import 'icon_hash.dart';
import 'public_page_meta.dart';
import 'sns_tile_metadata.dart';
import 'user_action_config.dart';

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
    // 開いている間は後ろを触れない。外を押すと閉じる (D-788)。
    barrierBehavior: OverlayBarrierBehavior.dismissDiscard,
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


/// プラグインのボタンを押した (D-954): FOW を閉じてからプラグインを呼ぶ(プラグインの FOW / コンポーザーが上に出せるように)。
Future<void> runUserPluginAction(WidgetRef ref, ({SlotPlugin plugin, SlotActionDecl action}) x, UserSummary user, {int column = 0, bool closePreview = true}) async {
  if (closePreview) ref.read(overlayManagerProvider).close('accountPreview');
  final message = await ref.read(slotPluginsProvider.notifier).userAction(
        x.plugin,
        actionId: x.action.id,
        user: SnsWire.user(user),
        account: {'sns': user.account.kind.name, 'instance': user.account.instance, 'handle': user.account.handle},
        column: column,
      );
  if (message != null && message.isNotEmpty) ref.read(rootMessengerKeyProvider).currentState?.showSnackBar(SnackBar(content: Text(message)));
}

/// 1 枚のカードの中身 (D-789)。サービスの名前を出すかは、ほかのカードのサーバーのアイコンと比べて決める。
class _CardInfo {
  _CardInfo({
    required this.key,
    required this.avatar,
    required this.label,
    required this.handle,
    required this.serviceKey,
    required this.serverName,
    this.serverIcon,
    this.server,
    this.onTap,
    this.onLongPress,
  });
  final Key key;
  final Uri? avatar;
  final String label;

  /// 名前の下の行(`@handle`、OGP のカードは URL の短い形)。null = 出さない。
  final String? handle;

  /// どのサービス / サーバーか(大小文字なしのホスト。RASQ は `rasq`)。違うサービスどうしだけ比べる。
  final String serviceKey;
  final String serverName;
  final Uri? serverIcon;

  /// アイコンの代わりの印(RASQ / YouTube / Reddit)。サービスごとに違う絵なので、比べない。
  final Widget? server;
  final VoidCallback? onTap;
  final ValueChanged<BuildContext>? onLongPress;
}

/// プロフィールの文の中の URL のうち、SNS のアカウントとして読まなかったもの(OGP のカードの候補、D-789)。
List<Uri> webLinksInProfile(UserProfile p, {required AccountId viewing, int limit = 4}) {
  final texts = [p.description ?? '', for (final f in p.fields) f.value, if (p.url != null) p.url.toString()];
  final url = RegExp(r'''https://[^\s<>"'`）)\]」』、。]+''');
  final out = <Uri>[];
  final seen = <String>{};
  for (final t in texts) {
    for (final m in url.allMatches(t)) {
      final u = Uri.tryParse(m.group(0)!.replaceFirst(RegExp(r'[.,!?:;]+$'), ''));
      if (!isPublicWebUrl(u) || u!.pathSegments.where((s) => s.isNotEmpty).isEmpty) continue;
      // SNS のアカウント(タイルで出すもの)と、見ている人のサーバーのページは除く。
      if (snsTilesInText([u.toString()], viewing: viewing).isNotEmpty || externalSnsAccount(u) != null) continue;
      if (u.host.toLowerCase() == viewing.instance.toLowerCase()) continue;
      if (!seen.add(u.toString())) continue;
      out.add(u);
      if (out.length >= limit) return out;
    }
  }
  return out;
}

/// サービスの名前を出すカード (D-789、ユーザー指定 2026-12-04「別のサービスで ImageHash が似ているアイコンが出た場合だけ、
/// 一番下にサービス名を表示」): 違うサービスのカードに、同じ URL か dHash の違いが [iconHashSimilarDistance] 以内のアイコンが
/// あるとき。アイコンが取れなかったカード(印が無い)も、どこのものか分からないので名前を出す。
List<bool> serviceNameNeeded(List<({String service, Uri? icon, Uint8List? hash, bool mark})> cards) => [
      for (final (i, a) in cards.indexed)
        (a.icon == null && !a.mark) ||
            cards.indexed.any((e) {
              final (j, b) = e;
              if (i == j || a.service == b.service || a.icon == null || b.icon == null) return false;
              if (a.icon == b.icon) return true;
              return a.hash != null && b.hash != null && hashDistance(a.hash!, b.hash!) <= iconHashSimilarDistance;
            }),
    ];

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
    // RASQ アカウントの人 (D-931): SNS のプロフィールもサーバーも無い(前はここで SNS に問い合わせて失敗し、読み込み中のまま
    // / 空のままだった)。RASQ アカウントのページ(公開プロフィール)から、RASQ のカード + 出している SNS アカウントのタイル。
    final isRasq = user.account.kind == SnsKind.other && user.account.instance == rasqPostInstance;
    final rasqPage = isRasq ? ref.watch(rasqAccountPageProvider(user.handle)) : null;
    final profile = isRasq
        ? const AsyncData<UserProfile?>(null)
        : ref.watch(userProfileProvider((id: user.id, account: account))).whenData<UserProfile?>((v) => v);
    final hasApi = ref.watch(rasqAccountPageApiProvider) != null;
    final owner = hasApi && !isRasq
        ? ref.watch(rasqSnsOwnerProvider(user.account.key))
        : const AsyncData<RasqSnsOwner?>(null);
    final p = profile.value;
    final o = owner.value;
    final rp = rasqPage?.value?.profile;
    // ユーザーページの「アカウント」欄と同じ並び (D-795)。
    final tiles = isRasq ? (rp?.snsAccounts ?? const <RasqSnsTile>[]) : profileAccountTiles(p, owner: o, viewing: user.account, kindOf: snsKindOfHost(ref.watch(usableSessionsProvider)));
    final webLinks = p == null ? const <Uri>[] : webLinksInProfile(p, viewing: user.account);
    final webMetas = [for (final u in webLinks) (url: u, meta: ref.watch(publicPageMetaProvider(u)))];
    final loading = profile.isLoading || owner.isLoading || (rasqPage?.isLoading ?? false) || webMetas.any((w) => w.meta.isLoading);
    final server = isRasq ? null : ref.watch(serverInfoProvider(user.account.instance)).value;
    final currentHome = isRasq || server?.iconUrl != null ? null : watchServerHomeMeta(ref, user.account.instance);
    final avatar = rp?.avatarUrl ?? p?.summary.avatarUrl ?? user.avatarUrl;
    final origin = navigationContext ?? context;
    final manager = ref.read(overlayManagerProvider);
    void closePreview() {
      if (navigationContext != null) manager.close('accountPreview');
    }

    String host(Uri u) => u.host.toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
    final infos = <_CardInfo>[
      if (isRasq)
        _CardInfo(
          key: const ValueKey('accountPreview.rasq'),
          avatar: avatar,
          label: (rp?.displayName ?? '').isNotEmpty ? rp!.displayName : (user.displayName.isEmpty ? user.handle : user.displayName),
          handle: '@${user.handle}',
          serviceKey: 'rasq',
          server: const RasqBrandIcon(size: 14),
          serverName: 'RASQ',
          onTap: () {
            final link = TileLink.rasqAccount(ref, user.handle);
            closePreview();
            if (origin.mounted) link.open(origin);
          },
          onLongPress: (anchor) => TileLink.rasqAccount(ref, user.handle).choose(
            anchor,
            navigationContext: origin,
            ownerId: navigationContext == null ? null : 'accountPreview',
            beforeOpen: closePreview,
          ),
        )
      else if (avatar != null || server?.iconUrl != null || currentHome?.icon != null)
        _CardInfo(
          key: const ValueKey('accountPreview.current'),
          avatar: avatar,
          label: user.displayName.isEmpty ? user.handle : user.displayName,
          handle: '@${user.handle}',
          serviceKey: user.account.instance.toLowerCase(),
          serverIcon: server?.iconUrl ?? currentHome?.icon,
          serverName: server?.name ?? currentHome?.siteName ?? user.account.instance,
        ),
      if (o != null)
        _CardInfo(
          key: const ValueKey('accountPreview.rasq'),
          avatar: o.account.avatarUrl,
          label: o.account.label,
          handle: '@${o.account.handle}',
          serviceKey: 'rasq',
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
        () {
          final badge = watchSnsTileBadge(ref, t);
          return _CardInfo(
            key: ValueKey('accountPreview.tile.${t.key}'),
            avatar: watchSnsTileAvatar(ref, t),
            label: (t.displayName ?? '').isNotEmpty
                ? t.displayName!
                : (t.kind == 'bluesky' ? ref.watch(blueskyPublicProfileProvider(t.handle)).value?.displayName : null) ?? t.label,
            handle: '@${t.handle}',
            serviceKey: t.instance.toLowerCase(),
            server: snsTileServiceIcon(t),
            serverIcon: badge.icon,
            serverName: badge.name,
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
        }(),
      // OGP からアイコンと名前が取れる URL (D-789、Pixiv のユーザーページなど)。
      for (final w in webMetas)
        if (w.meta.value case final m? when m.title != null && m.image != null)
          _CardInfo(
            key: ValueKey('accountPreview.web.${w.url}'),
            avatar: m.image,
            label: m.title!,
            handle: InlineSpans.shortUrl(w.url.toString()),
            serviceKey: host(w.url),
            serverIcon: m.icon ?? watchServerHomeMeta(ref, w.url.host)?.icon,
            serverName: m.siteName ?? host(w.url),
            onTap: () {
              closePreview();
              if (origin.mounted) TileLink.preview(w.url).open(origin);
            },
            onLongPress: (anchor) => TileLink.preview(w.url).choose(
              anchor,
              navigationContext: origin,
              ownerId: navigationContext == null ? null : 'accountPreview',
              beforeOpen: closePreview,
            ),
          ),
    ];
    final showName = serviceNameNeeded([
      for (final c in infos)
        (
          service: c.serviceKey,
          icon: c.serverIcon,
          hash: c.serverIcon == null ? null : ref.watch(iconHashProvider(c.serverIcon!)).value,
          mark: c.server != null,
        ),
    ]);
    final cards = [for (final (i, c) in infos.indexed) _Card(info: c, showServerName: showName[i])];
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
        child: _withSettings(context, ref, _withPlugins(context, ref, cards.isEmpty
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
              ))),
      ),
    );
  }

  /// いちばん上に設定のボタン (D-977、ユーザー指定 2026-12-18「アイコン長押しFOWの最上部に設定ボタン」): 長押しのボタンの
  /// 並びと条件の設定 (D-975) へ。前はプラグインのボタンの横の小さい ⚙ だけで、プラグインが無いと出なかった。
  Widget _withSettings(BuildContext context, WidgetRef ref, Widget body) {
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Align(
        alignment: Alignment.centerRight,
        child: TextButton.icon(
          key: const ValueKey('accountPreview.settings'),
          style: TextButton.styleFrom(visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.sm)),
          icon: const Icon(Icons.settings_outlined, size: 18),
          label: Text(context.l10n.userActionConfigLongPressSettings),
          onPressed: () {
            final nav = navigationContext ?? context;
            ref.read(overlayManagerProvider).close('accountPreview');
            nav.push(Routes.settingsUserActions);
          },
        ),
      ),
      body,
    ]);
  }

  /// カードの下にプラグインのボタン (D-954)。無ければカードだけ。
  Widget _withPlugins(BuildContext context, WidgetRef ref, Widget cards) {
    // 並び・出す / 隠す・出す条件はアイコン長押しのボタンの構成から (D-975)。
    final installed = ref.watch(userPluginActionsProvider);
    if (installed.isEmpty) return cards;
    final actions = arrangeUserActions(installed, ref.watch(userActionConfigProvider), user, mine: isMyAccount(ref, user));
    final scheme = Theme.of(context).colorScheme;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      cards,
      Padding(
        padding: const EdgeInsets.only(top: RasqSpacing.sm),
        child: Wrap(key: const ValueKey('accountPreview.plugins'), spacing: RasqSpacing.xs, runSpacing: RasqSpacing.xs, children: [
          for (final x in actions)
            ActionChip(
              key: ValueKey('accountPreview.plugin.${x.plugin.id}.${x.action.id}'),
              avatar: Icon(materialIconByName(x.action.icon) ?? Icons.extension_outlined, size: 16, color: scheme.primary),
              label: Text(x.action.label),
              tooltip: x.plugin.manifest.name,
              onPressed: () => runUserPluginAction(ref, x, user, closePreview: navigationContext != null),
            ),
        ]),
      ),
    ]);
  }
}

/// 1 つのアカウント: 大きいアイコン(右下にサーバー / サービスのアイコン)、名前、@ハンドル。サービスの名前は
/// [showServerName] のときだけいちばん下に (D-789)。
class _Card extends ConsumerWidget {
  const _Card({required this.info, required this.showServerName});
  final _CardInfo info;
  final bool showServerName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final c = info;
    final serverIcon = c.serverIcon;
    Widget? badge;
    if (c.server != null || serverIcon != null) {
      badge = Container(
        width: 24,
        height: 24,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: c.server != null
            ? Center(child: c.server)
            : ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: Image.network(
                  serverIcon.toString(),
                  fit: BoxFit.cover,
                  webHtmlElementStrategy: rasqWebImageStrategy,
                  errorBuilder: (_, _, _) => Icon(Icons.dns_outlined, size: 14, color: scheme.onSurfaceVariant),
                ),
              ),
      );
      badge = _imageControl(context, ref, serverIcon, c.serverName, 'server', badge);
    }
    return InkWell(
      key: c.key,
      borderRadius: BorderRadius.circular(12),
      onTap: c.onTap,
      onLongPress: c.onLongPress == null ? null : () => c.onLongPress!(context),
      child: SizedBox(
        width: 96,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 72,
                height: 68,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Align(
                      alignment: Alignment.topCenter,
                      child: _imageControl(
                        context,
                        ref,
                        c.avatar,
                        c.label,
                        'user',
                        RasqAvatar(imageUrl: c.avatar, size: 64, fallbackLabel: c.label),
                        // アイコンの長押しも、カードの長押しと同じ開き方の FOW (D-794)。短押しは拡大のまま。
                        onLongPress: c.onLongPress == null ? null : () => c.onLongPress!(context),
                      ),
                    ),
                    if (badge != null) Positioned(right: 0, bottom: 0, child: badge),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                c.label,
                style: RasqTypography.bodySmall.copyWith(
                  fontWeight: FontWeight.w700,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (c.handle != null)
                Text(
                  c.handle!,
                  style: RasqTypography.caption.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              if (showServerName) ...[
                const SizedBox(height: 4),
                Text(
                  c.serverName,
                  key: ValueKey('accountPreview.serverName.${c.serviceKey}'),
                  style: RasqTypography.caption.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontSize: 10,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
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
  Widget child, {
  VoidCallback? onLongPress,
}) {
  if (url == null) {
    return onLongPress == null ? child : GestureDetector(onLongPress: onLongPress, child: child);
  }
  void preview() {
    ref
        .read(overlayManagerProvider)
        .showFow<void>(
          id: 'accountPreview.image',
          ownerId: 'accountPreview',
          // 開いている間は後ろを触れない。外を押すと閉じる (D-788)。
          barrierBehavior: OverlayBarrierBehavior.dismissDiscard,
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
    onLongPress: onLongPress ?? preview,
    child: child,
  );
}
