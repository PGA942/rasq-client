import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide Page;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/providers.dart';
import '../../app/rasq_open_link.dart';
import '../../app/rasq_links.dart';
import '../../app/router.dart';
import '../../backend/orgate_client.dart' show centralBaseUrlProvider;
import '../../l10n/l10n.dart';
import '../child_safe/child_safe_providers.dart' show childGateProvider;
import '../settings/settings_dsl.dart' show settingsAreaProvider, timelineDisplayArea;
import '../../app/navigation.dart' show openOverFullScreen, openPostInThirdColumn, openUserInThirdColumn;

/// 設定 → タイムラインの表示 →「RASQ のリンクをアプリで開く」(D-646、既定オン)。Web 版では「アプリへ自動で移る」。
const openRasqLinksKey = 'openRasqLinks';

final openRasqLinksInAppProvider = FutureProvider<bool>((ref) async => (await ref.watch(settingsAreaProvider(timelineDisplayArea).future))[openRasqLinksKey] != false);

/// 外へ開く口(テストで差し替える)。
final externalUrlLauncherProvider = Provider<Future<void> Function(Uri)>((ref) => (url) async {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    });

/// 投稿 / プロフィールの中のリンクを押した: この Central の共有リンクなら初期設定でアプリの中へ、ほかはブラウザへ。
Future<void> openLinkFromPost(BuildContext context, Uri url) async {
  final container = ProviderScope.containerOf(context, listen: false);
  if (url.scheme == rasqLinkScheme && url.host == 'rai') {
    final location = rasqDeepLinkLocation(url);
    if (location != null && location != Routes.home) unawaited(container.read(routerProvider).push(location));
    return;
  }
  final target = rasqOpenTargetIn(url, container.read(centralBaseUrlProvider));
  if (target != null && (kIsWeb || await container.read(openRasqLinksInAppProvider.future))) {
    unawaited(container.read(routerProvider).push('${Routes.openLink}#${target.fragment}'));
    return;
  }
  await container.read(externalUrlLauncherProvider)(url);
}

String? _webStartFragment;

/// Web 版の起動時に `#` の後ろを控える(path の URL の組み立て `usePathUrlStrategy` は `#` の後ろを捨てる)。
void captureOpenLinkFragment() {
  if (kIsWeb && Uri.base.path.endsWith(Routes.openLink) && Uri.base.fragment.isNotEmpty) _webStartFragment = Uri.base.fragment;
}

/// ルーターが `#` の無い `/open` を受けたときの行き先(Web 版の起動時だけ)。
String? openLinkStartLocation(Uri location) {
  final fragment = _webStartFragment;
  if (fragment == null || location.fragment.isNotEmpty || RasqOpenTarget.parse(fragment) == null) return null;
  return '${Routes.openLink}#$fragment';
}

/// 共有リンクの着地 (`/open#…`)。
///
/// - 開けるアカウント(投稿 = 同じ SNS の同じサーバー、ユーザー = 同じ SNS)があれば、その画面へ置き換わる。
/// - 無ければ「元のサービスで開く」。
/// - Web 版を携帯のブラウザで開いたときは、初期設定でアプリ(`rasq://open#…`)へも飛ばす(画面のスイッチで切れる)。
class OpenLinkScreen extends ConsumerStatefulWidget {
  const OpenLinkScreen({super.key, required this.fragment});
  final String fragment;

  @override
  ConsumerState<OpenLinkScreen> createState() => _OpenLinkScreenState();
}

class _OpenLinkScreenState extends ConsumerState<OpenLinkScreen> {
  late final RasqOpenTarget? _target = RasqOpenTarget.parse(widget.fragment);
  var _busy = true;

  bool get _mobileWeb => kIsWeb && (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_open()));
  }

  Future<void> _open() async {
    final target = _target;
    if (target == null) return setState(() => _busy = false);
    try {
      if (_mobileWeb && await ref.read(openRasqLinksInAppProvider.future)) await _openApp(target);
      if (!mounted) return;
      final found = await _find(target);
      if (!mounted) return;
      if (found != null) {
        // リンクで積み替わっている最中に置き換えると、下のタブの枠が 2 つになる(GlobalKey の重なり)。入り終わってから。
        await _entered();
        if (!mounted) return;
        return _replace(found.location, found.extra);
      }
    } catch (e) {
      debugPrint('open link ${target.fragment}: $e');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _entered() async {
    final animation = ModalRoute.of(context)?.animation;
    if (animation == null || animation.isCompleted) return;
    final done = Completer<void>();
    void listen(AnimationStatus status) {
      if (status != AnimationStatus.forward && !done.isCompleted) done.complete();
    }

    animation.addStatusListener(listen);
    await done.future.timeout(const Duration(seconds: 1), onTimeout: () {});
    animation.removeStatusListener(listen);
    await WidgetsBinding.instance.endOfFrame;
  }

  Future<({String location, Object extra})?> _find(RasqOpenTarget target) async {
    await ref.read(sessionsProvider.future);
    if (!mounted) return null;
    final current = ref.read(currentAccountProvider);
    final accounts = [
      for (final s in ref.read(usableSessionsProvider))
        if (s.account.kind == target.kind && (!target.isPost || target.kind == SnsKind.bluesky || s.account.instance.toLowerCase() == target.host)) s.account,
    ];
    if (accounts.isEmpty) return null;
    final account = accounts.contains(current) ? current! : accounts.first;
    final session = ref.read(sessionForAccountProvider(account.key));
    if (session == null) return null;
    const timeout = Duration(seconds: 15);
    if (target.postId case final id?) {
      final post = await session.post(id).timeout(timeout);
      // 見守りの表示制限は、リンクから開いても同じ。
      if (!mounted || ref.read(childGateProvider).filterPosts([post]).isEmpty) return null;
      return (location: '/post/${Uri.encodeComponent(post.id)}', extra: post);
    }
    final name = target.name!;
    final UserProfile? profile;
    if (target.kind == SnsKind.bluesky) {
      profile = await session.user(name).timeout(timeout);
    } else {
      profile = await session.userByHandle(name, host: target.host == account.instance.toLowerCase() ? null : target.host).timeout(timeout);
    }
    if (profile == null) return null;
    final u = profile.summary;
    return (location: '/user/${Uri.encodeComponent(u.id)}?account=${Uri.encodeQueryComponent(account.key)}', extra: u);
  }

  void _replace(String location, Object extra) {
    // 幅の広い画面 (D-705): この着地を閉じてタブへ戻り、第3カラムに開く(カラムの分割を保つ)。
    final account = Uri.parse(location).queryParameters['account'];
    if (openOverFullScreen(context, (c, base) {
      if (extra is Post) openPostInThirdColumn(c, extra, base: base);
      if (extra is UserSummary) openUserInThirdColumn(c, extra, account: account, base: base);
    })) {
      return;
    }
    final router = GoRouter.of(context);
    if (router.canPop()) {
      router.pushReplacement(location, extra: extra);
    } else {
      // リンクから起動した: 戻る先はホーム。
      router.go(Routes.home);
      WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(router.push(location, extra: extra)));
    }
  }

  Future<void> _openApp(RasqOpenTarget target) async {
    try {
      await launchUrl(target.appUrl, mode: LaunchMode.externalApplication, webOnlyWindowName: '_self');
    } catch (e) {
      debugPrint('open link app: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final target = _target;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      key: const ValueKey('openLink.screen'),
      appBar: AppBar(title: Text(l10n.postOpenLinkTitle), leading: IconButton(icon: const Icon(Icons.close), tooltip: l10n.postShareClose, onPressed: () => GoRouter.of(context).canPop() ? GoRouter.of(context).pop() : GoRouter.of(context).go(Routes.home))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(RasqSpacing.page), children: [
            Text(
              target == null ? l10n.postOpenLinkInvalid : (_busy ? l10n.postOpenLinkLoading : l10n.postOpenLinkNoAccount),
              textAlign: TextAlign.center,
              style: RasqTypography.body.copyWith(color: scheme.onSurface),
            ),
            if (_busy && target != null) const Padding(padding: EdgeInsets.all(RasqSpacing.md), child: RasqLoading()),
            if (target != null) ...[
              if (kIsWeb) ...[
                const SizedBox(height: RasqSpacing.md),
                FilledButton(key: const ValueKey('openLink.app'), onPressed: () => _openApp(target), child: Text(l10n.postOpenLinkApp)),
              ],
              const SizedBox(height: RasqSpacing.md),
              OutlinedButton(
                key: const ValueKey('openLink.original'),
                onPressed: () => ref.read(externalUrlLauncherProvider)(target.originalUrl),
                child: Text(l10n.postOpenLinkOriginal(target.host)),
              ),
              if (_mobileWeb)
                SwitchListTile(
                  key: const ValueKey('openLink.auto'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.postOpenLinkAuto),
                  value: ref.watch(openRasqLinksInAppProvider).value ?? true,
                  onChanged: (v) => ref.read(settingsAreaProvider(timelineDisplayArea).notifier).set(openRasqLinksKey, v),
                ),
            ],
          ]),
        ),
      ),
    );
  }
}
