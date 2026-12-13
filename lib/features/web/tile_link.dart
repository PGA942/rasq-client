import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:plugin_runtime/plugin_runtime.dart' show WasmSnsPlugin;
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../backend/orgate_client.dart' show centralBaseUrlProvider;
import '../../backend/rasq_account_page_api.dart' show RasqSnsTile;
import '../../l10n/l10n.dart';
import '../../shell/third_column.dart' show fowColumnOf;
import '../child_safe/child_safe_providers.dart' show childGateProvider;
import '../post/open_link.dart' show externalUrlLauncherProvider;
import '../settings/settings_dsl.dart' show settingsAreaProvider;
import '../vc/astell_post_share.dart' show parseSnsPostUrl;
import 'content_menu.dart';

const tileLinkSettingsArea = 'appearance.tileLinks';

/// アプリ内ブラウザ(url_launcher の `inAppBrowserView` = iOS の SFSafariViewController / Android の Custom Tabs)。
/// 開けなければ false(呼び出し側が外部のブラウザへ)。
final inAppBrowserLauncherProvider = Provider<Future<bool> Function(Uri)>((ref) {
  // nosemgrep: rasq-client-launch-url-external — アプリ内 WebView ではなく OS のブラウザの画面(SFSafariViewController / Custom Tabs)。ドメインと閉じるボタンが常に出て、アプリからページの JavaScript も Cookie も触れないので、ページがアプリの顔をして動くことはない。長押しの FOW でユーザーが選んだときだけ使う(D-790、2026-12-04 ユーザー承認)。
  return (url) => launchUrl(url, mode: LaunchMode.inAppBrowserView);
});

enum TileLinkKind {
  account('accountTap'),
  preview('previewTap');

  const TileLinkKind(this.setting);
  final String setting;
}

typedef TileLinkOpen = void Function(BuildContext context);
typedef _FindNative = Future<TileLinkOpen?> Function(
  ProviderContainer container,
  AccountSession account,
);

Uri? _webUrl(Uri? url) =>
    url != null &&
        (url.isScheme('http') || url.isScheme('https')) &&
        url.host.isNotEmpty &&
        url.userInfo.isEmpty
    ? url
    : null;

class TileLink {
  const TileLink._(
    this.kind,
    this.url, {
    this.direct,
    this.sns,
    this.host,
    this.postLookup = false,
    this._find,
  });

  factory TileLink.account(RasqSnsTile tile) =>
      TileLink._profile(tile, TileLinkKind.account);

  factory TileLink._profile(RasqSnsTile tile, TileLinkKind kind) => TileLink._(
    kind,
    _webUrl(tile.profileUrl),
    sns: tile.kind,
    host: tile.instance,
    find: (container, account) async {
      final session = container.read(pluginRegistryProvider).session(account);
      final profile = await session.userByHandle(
        tile.handle,
        host:
            tile.instance.toLowerCase() ==
                account.account.instance.toLowerCase()
            ? null
            : tile.instance,
      );
      return profile == null
          ? null
          : (BuildContext context) =>
                context.pushUser(profile.summary, account: account.account.key);
    },
  );

  factory TileLink.rasqAccount(
    WidgetRef ref,
    String handle, {
    String? fromSns,
  }) => TileLink._(
    TileLinkKind.account,
    // A profile hint must be verified by the native account page first.
    fromSns == null
        ? _webUrl(
            ref
                .read(centralBaseUrlProvider)
                ?.resolve('/@${Uri.encodeComponent(handle)}'),
          )
        : null,
    direct: (context) => context.pushRasqAccount(handle, fromSns: fromSns),
  );

  factory TileLink.preview(Uri url, {TileLinkOpen? direct}) {
    final web = _webUrl(url);
    final post = web == null ? null : parseSnsPostUrl(web.toString());
    if (post != null) {
      return TileLink._(
        TileLinkKind.preview,
        web,
        sns: post.sns,
        host: post.sns == 'bluesky' ? post.instance : web!.authority,
        postLookup: true,
        find: (container, account) async {
          final session = container
              .read(pluginRegistryProvider)
              .session(account);
          final metadata = await session.post(post.id);
          if (container.read(childGateProvider).filterPosts([
            metadata,
          ]).isEmpty) {
            return null;
          }
          return (BuildContext context) => context.pushPost(metadata);
        },
      );
    }
    final segments = web?.pathSegments ?? const <String>[];
    final (kind, handle) = switch (segments) {
      ['profile', final name]
          when web!.host == 'bsky.app' || web.host == 'staging.bsky.app' =>
        ('bluesky', name),
      [final name] when name.startsWith('@') => (
        'fediverse',
        name.substring(1),
      ),
      ['users', final name] => ('fediverse', name),
      _ => ('', ''),
    };
    if (direct == null &&
        web != null &&
        RegExp(r'^[A-Za-z0-9_][A-Za-z0-9_.:-]*$').hasMatch(handle)) {
      return TileLink._profile(
        RasqSnsTile(
          kind: kind,
          instance: web.authority,
          handle: handle,
          profileUrl: web,
        ),
        TileLinkKind.preview,
      );
    }
    return TileLink._(TileLinkKind.preview, web, direct: direct);
  }

  final TileLinkKind kind;
  final Uri? url;
  final TileLinkOpen? direct;
  final String? sns;
  final String? host;
  final bool postLookup;
  final _FindNative? _find;

  /// アカウントを選んで開けるリンクか(行き先を探す手段がある)。
  bool get findsNative => _find != null;

  /// 開けるアカウント(いまのアカウントが先)。
  List<AccountSession> accounts(ProviderContainer container) {
    if (_find == null) return const [];
    final registry = container.read(pluginRegistryProvider);
    final matching = container.read(usableSessionsProvider).where((account) {
      final id = account.account;
      final service = sns == 'fediverse'
          ? (id.kind.name == 'misskey' || id.kind.name == 'mastodon') &&
                id.instance.toLowerCase() == host?.toLowerCase()
          : accountServes(id, sns ?? '', host ?? '');
      final plugin = registry.plugin(account.pluginId);
      // WASM の post() は返信も含むスレッドを取得するため、事前確認には使わない。
      return service &&
          plugin != null &&
          !(postLookup && plugin is WasmSnsPlugin);
    }).toList();
    final current = container.read(currentAccountProvider)?.key;
    final index = matching.indexWhere((s) => s.account.key == current);
    if (index > 0) matching.insert(0, matching.removeAt(index));
    return matching;
  }

  /// そのアカウントで開けるか確かめて、開く関数(開けなければ null)。
  Future<TileLinkOpen?> lookup(
    ProviderContainer container,
    AccountSession account,
  ) async {
    final key = account.account.key;
    final current = accounts(container)
        .where((s) => s.account.key == key)
        .firstOrNull;
    if (current == null) return null;
    try {
      final open = await _find!(
        container,
        current,
      ).timeout(const Duration(seconds: 6));
      if (open == null ||
          !accounts(container).any((s) => s.account.key == key)) {
        return null;
      }
      return (BuildContext context) {
        if (accounts(container).any((s) => s.account.key == key)) {
          open(context);
        }
      };
    } catch (_) {
      return null;
    }
  }

  /// 「アプリ内ブラウザで開く」を出せるか(Web の行き先があり、見守りで Web を止めていない)。
  bool canBrowse(ProviderContainer container) =>
      url != null && container.read(childGateProvider).searchAllowed('web');

  Future<void> browse(ProviderContainer container) async {
    final launch = container.read(inAppBrowserLauncherProvider);
    final external = container.read(externalUrlLauncherProvider);
    try {
      if (await launch(url!)) return;
    } on PlatformException {
      // アプリ内ブラウザを開けなければ外部のブラウザへ。
    }
    await external(url!);
  }

  Future<void> open(BuildContext context) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final external = container.read(externalUrlLauncherProvider);
    final preference = (await container
        .read(settingsAreaProvider(tileLinkSettingsArea).future)
        .catchError((Object _) => const <String, Object?>{}))[kind.setting];
    if (!context.mounted) return;
    if (url != null &&
        (preference == 'web' ||
            (preference == null && kind == TileLinkKind.preview))) {
      return external(url!);
    }
    final account = accounts(container).firstOrNull;
    final native =
        direct ?? (account == null ? null : await lookup(container, account));
    if (!context.mounted) return;
    if (native != null) return native(context);
    if (url != null) return external(url!);
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(context.l10n.profilePageTileNoDestination)),
    );
  }

  /// 長押しのメニュー (D-788 → D-917: 本文の長押しと同じ [ContentMenu])。[target] = 本文の中のリンクから(引用の文字に使う)。
  Future<void> choose(
    BuildContext anchorContext, {
    BuildContext? navigationContext,
    String? ownerId,
    VoidCallback? beforeOpen,
    Rect? anchorRect,
    RasqLinkTarget? target,
  }) async {
    final origin = navigationContext ?? anchorContext;
    if (!origin.mounted || !anchorContext.mounted) return;
    final container = ProviderScope.containerOf(origin, listen: false);
    final l = origin.l10n;
    final box = anchorContext.findRenderObject() as RenderBox;
    final picked = await container
        .read(overlayManagerProvider)
        .showFow<TileLinkOpen>(
          id: contentMenuFowId,
          ownerId: ownerId,
          // 開いている間は後ろを触れない。外を押すと閉じる (D-788)。
          barrierBehavior: OverlayBarrierBehavior.dismissDiscard,
          spec: FowSpec(
            title: l.profilePageLinkDestination,
            cancelText: MaterialLocalizations.of(origin).closeButtonTooltip,
            columnIndex: fowColumnOf(origin),
            anchor: anchorRect ?? box.localToGlobal(Offset.zero) & box.size,
            initialHeightFactor: 0.44,
          ),
          builder: (context, handle) => ContentMenu(
            target: target ?? (url == null ? null : RasqLinkTarget(url!)),
            link: this,
            container: container,
            onDone: handle.close,
            onOpen: (open) => handle.close(result: open),
          ),
        );
    if (origin.mounted && picked != null) {
      beforeOpen?.call();
      picked(origin);
    }
  }
}

/// An OGP-style banner with the same short- and long-press behavior as profile tiles.
class NavigableLinkBanner extends StatelessWidget {
  const NavigableLinkBanner({
    super.key,
    required this.link,
    required this.url,
    this.title,
    this.description,
    this.imageUrl,
  });
  final TileLink link;
  final Uri url;
  final String? title;
  final String? description;
  final Uri? imageUrl;

  @override
  Widget build(BuildContext context) => RasqLinkBanner(
    url: url,
    title: title,
    description: description,
    imageUrl: imageUrl,
    onTap: () => link.open(context),
    onLongPress: () => link.choose(context),
  );
}
