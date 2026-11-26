import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/l10n.dart';
import '../../session/session_providers.dart';
import '../../shell/headers.dart';
import '../settings/settings_dsl.dart';
import 'misskey_achievements.dart';
import 'notification_prefs.dart';

final _milestone = RegExp(
  r'^(notes|login|following|followers|passedSinceAccountCreated)(\d+)$',
);
String achievementLabel(AppLocalizations l, String id) {
  final m = _milestone.firstMatch(id);
  return m == null
      ? l.achievementsCondition(id, id)
      : l.achievementsMilestone(m[1]!, id, m[2]!);
}

Future<void> openMisskeyWeb(
  BuildContext context,
  AccountId account,
  String type,
) async {
  final uri = misskeyWebDestination(account, type);
  if (uri != null) {
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // Surface the same retryable failure as a false launch result.
    }
  }
  if (context.mounted) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(context.l10n.achievementsOpenError)));
  }
}

/// 実績の詳しいところ。[manager] と [anchor](通知のトロフィーのアイコンの場所)があれば、そのアイコンから出る FOW
/// (D-704、ユーザー指定 2026-11-26「通知アイコンから出現する感じ」)。無ければ(実績の一覧から)ダイアログ。
Future<void> openAchievementDetails(
  BuildContext context,
  AccountId account,
  SnsAchievement item, {
  OverlayManager? manager,
  Rect? anchor,
}) async {
  final l = context.l10n;
  final format = MaterialLocalizations.of(context);
  final time = item.unlockedAt?.toLocal();
  Widget details(BuildContext ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (time != null)
            ListTile(
              key: const ValueKey('achievement.date'),
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(l.achievementsDate),
              subtitle: Text('${format.formatFullDate(time)} · ${format.formatTimeOfDay(TimeOfDay.fromDateTime(time))}'),
            ),
          ListTile(contentPadding: EdgeInsets.zero, dense: true, title: Text(l.achievementsServer), subtitle: Text(account.toString())),
          SelectableText('${l.achievementsId} · ${item.id}', style: Theme.of(ctx).textTheme.bodySmall),
        ],
      );
  if (manager != null && anchor != null) {
    final web = await manager.showTetheredPanel<bool>(
      id: 'notif.achievement',
      anchor: anchor,
      title: achievementLabel(l, item.id),
      anchorChild: Icon(Icons.emoji_events_outlined, size: 24, color: Theme.of(context).colorScheme.primary),
      cancelText: format.closeButtonLabel,
      confirmText: l.achievementsWeb,
      onConfirm: () => true,
      builder: (ctx) => Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), child: details(ctx)),
    );
    if (web == true && context.mounted) await openMisskeyWeb(context, account, 'achievementEarned');
    return;
  }
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.emoji_events_outlined),
      title: Text(achievementLabel(l, item.id)),
      content: details(ctx),
      actions: [
        TextButton(onPressed: () => openMisskeyWeb(ctx, account, 'achievementEarned'), child: Text(l.achievementsWeb)),
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(format.closeButtonLabel)),
      ],
    ),
  );
}

class MisskeyAchievementSettings extends ConsumerWidget {
  const MisskeyAchievementSettings({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref
        .watch(usableSessionsProvider)
        .map((s) => s.account)
        .where((a) => a.kind == SnsKind.misskey);
    if (accounts.isEmpty) return const SizedBox.shrink();
    final show = ref.watch(showMisskeyAchievementsProvider);
    final l = context.l10n;
    return Column(
      children: [
        RasqSwitchListTile(
          title: l.achievementsShow,
          value: show,
          onChanged: (enabled) async {
            await ref.read(settingsAreaProvider(notificationPrefsArea).future);
            if (ref.context.mounted) {
              await ref
                  .read(settingsAreaProvider(notificationPrefsArea).notifier)
                  .set('showMisskeyAchievements', enabled);
            }
          },
        ),
        if (show)
          for (final account in accounts)
            RasqListTile(
              title: l.achievementsTitle,
              subtitle: account.toString(),
              leading: const Icon(Icons.emoji_events_outlined),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => MisskeyAchievementsScreen(account: account),
                ),
              ),
            ),
      ],
    );
  }
}

class MisskeyAchievementsScreen extends ConsumerStatefulWidget {
  const MisskeyAchievementsScreen({super.key, required this.account});
  final AccountId account;
  @override
  ConsumerState<MisskeyAchievementsScreen> createState() =>
      _MisskeyAchievementsScreenState();
}

class _MisskeyAchievementsScreenState
    extends ConsumerState<MisskeyAchievementsScreen>
    with WidgetsBindingObserver {
  Timer? _timer;
  bool _visible = false;
  bool _attempted = false;
  bool _claimFailed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _schedule(state);

  void _schedule(AppLifecycleState? lifecycle) {
    if (!_visible || lifecycle != AppLifecycleState.resumed) {
      _timer?.cancel();
      _timer = null;
    } else if (!_attempted) {
      _timer ??= Timer(const Duration(minutes: 3), _claim);
    }
  }

  Future<void> _claim() async {
    _attempted = true;
    try {
      await ref
          .read(achievementTrackerProvider(widget.account))
          ?.record((_) => const ['viewAchievements3min']);
      if (mounted && _claimFailed) setState(() => _claimFailed = false);
    } catch (_) {
      if (mounted) setState(() => _claimFailed = true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final enabled = ref.watch(showMisskeyAchievementsProvider);
    final result = enabled
        ? ref.watch(earnedAchievementsProvider(widget.account))
        : null;
    _visible =
        ModalRoute.isCurrentOf(context) == true &&
        result?.hasValue == true &&
        ref.watch(achievementSessionProvider(widget.account)) != null;
    _schedule(WidgetsBinding.instance.lifecycleState);
    return Scaffold(
      appBar: RasqPageHeader(title: l.achievementsTitle),
      body: result?.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l.achievementsReadError),
              TextButton(
                onPressed: () =>
                    ref.invalidate(earnedAchievementsProvider(widget.account)),
                child: Text(l.notificationsRetry),
              ),
              TextButton(
                onPressed: () => openMisskeyWeb(
                  context,
                  widget.account,
                  'achievementEarned',
                ),
                child: Text(l.achievementsWeb),
              ),
            ],
          ),
        ),
        data: (state) => RefreshIndicator(
          onRefresh: () => ref
              .refresh(earnedAchievementsProvider(widget.account).future)
              .then<void>((_) {}),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(widget.account.toString()),
              ),
              if (_claimFailed)
                TextButton(
                  onPressed: _claim,
                  child: Text(l.achievementsClaimError),
                ),
              if (state.items.isEmpty) Center(child: Text(l.achievementsEmpty)),
              for (final item in state.items)
                RasqListTile(
                  leading: const Icon(Icons.emoji_events_outlined),
                  title: achievementLabel(l, item.id),
                  subtitle: item.unlockedAt == null
                      ? null
                      : MaterialLocalizations.of(context)
                            .formatMediumDate(item.unlockedAt!.toLocal()),
                  onTap: () =>
                      openAchievementDetails(context, widget.account, item),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
