import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/providers.dart' show overlayManagerProvider;
import '../../app/router.dart';
import '../../l10n/l10n.dart';
import '../../session/session_providers.dart';
import 'held_tokens.dart';

/// 「RASQ に預けたもの」の節 (D-853)。グループごとに並べ、1 件ずつ・まとめて消す。この端末のものは確かめてから。
class HeldTokensSection extends ConsumerStatefulWidget {
  const HeldTokensSection({super.key});
  @override
  ConsumerState<HeldTokensSection> createState() => _HeldTokensSectionState();
}

class _HeldTokensSectionState extends ConsumerState<HeldTokensSection> {
  bool _busy = false;

  void _say(String text) {
    if (mounted) ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(text)));
  }

  Future<bool> _confirm(String id, String title, String message) => ref.read(overlayManagerProvider).showAlert(
        id: id,
        title: title,
        message: message,
        confirmText: context.l10n.settingsTokensHeldRevokeConfirm,
        cancelText: context.l10n.settingsTokensHeldCancel,
        destructive: true,
      );

  Future<void> _revoke(HeldToken t) async {
    final l = context.l10n;
    if (t.current) {
      final message = switch (t.group) {
        HeldTokenGroup.rasqLogin => l.settingsTokensHeldRevokeCurrentRasq,
        HeldTokenGroup.webVault => l.settingsTokensHeldRevokeCurrentSns(t.label ?? t.id),
        _ => l.settingsTokensHeldRevokeCurrentOther,
      };
      if (!await _confirm('tokens.held.current', l.settingsTokensHeldRevokeCurrentTitle, message)) return;
    }
    setState(() => _busy = true);
    try {
      final out = await HeldTokensController(ref).revoke(t);
      _say(switch (out) {
        RevokeOutcome(signedOutRasq: true) => l.settingsTokensHeldRevokedSignedOut,
        RevokeOutcome(snsRevoked: true) => l.settingsTokensHeldRevokedSnsToo,
        RevokeOutcome(snsUnsupported: true) => l.settingsTokensHeldRevokedSnsManual,
        _ when t.group == HeldTokenGroup.postDeposit => l.settingsTokensHeldRevokedDeposit,
        _ => l.settingsTokensHeldRevoked,
      });
    } catch (e) {
      _say(l.settingsTokensHeldRevokeFailed('$e'));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        ref.invalidate(heldTokensProvider);
      }
    }
  }

  Future<void> _revokeElsewhere(HeldTokens all) async {
    final l = context.l10n;
    final n = all.elsewhere.length;
    if (n == 0) return;
    if (!await _confirm('tokens.held.elsewhere', l.settingsTokensHeldRevokeElsewhereTitle, l.settingsTokensHeldRevokeElsewhereMessage(n))) return;
    setState(() => _busy = true);
    try {
      final r = await HeldTokensController(ref).revokeElsewhere(all);
      _say(l.settingsTokensHeldRevokedMany(r.revoked, r.failed));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        ref.invalidate(heldTokensProvider);
      }
    }
  }

  String _groupTitle(HeldTokenGroup g) {
    final l = context.l10n;
    return switch (g) {
      HeldTokenGroup.rasqLogin => l.settingsTokensHeldGroupRasqLogin,
      HeldTokenGroup.webVault => l.settingsTokensHeldGroupWebVault,
      HeldTokenGroup.postDeposit => l.settingsTokensHeldGroupPostDeposit,
      HeldTokenGroup.snsShare => l.settingsTokensHeldGroupSnsShare,
      HeldTokenGroup.notify => l.settingsTokensHeldGroupNotify,
      HeldTokenGroup.cli => l.settingsTokensHeldGroupCli,
      HeldTokenGroup.centralOther => l.settingsTokensHeldGroupOther,
    };
  }

  String _date(DateTime d) => d.toLocal().toString().substring(0, 16);

  String? _subtitle(HeldToken t) {
    final l = context.l10n;
    final parts = <String>[
      if (t.current) l.settingsTokensHeldThisDevice,
      if (t.group == HeldTokenGroup.snsShare && t.detail == 'requested') l.settingsTokensHeldRequested,
      if (t.group == HeldTokenGroup.centralOther && (t.centralKind ?? '').isNotEmpty) t.centralKind!,
      if (t.lastUsedAt != null) l.settingsTokensHeldLastUsed(_date(t.lastUsedAt!)) else if (t.createdAt != null) l.settingsTokensHeldCreated(_date(t.createdAt!)),
    ];
    return parts.isEmpty ? null : parts.join(l.settingsCommonSeparator);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final held = ref.watch(heldTokensProvider);
    final all = held.value;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      RasqSectionHeader(
        title: l.settingsTokensHeldSection,
        trailing: all != null && all.elsewhere.isNotEmpty
            ? TextButton(
                key: const ValueKey('tokens.held.revokeElsewhere'),
                onPressed: _busy ? null : () => _revokeElsewhere(all),
                child: Text(l.settingsTokensHeldRevokeElsewhere),
              )
            : null,
      ),
      RasqCaption(l.settingsTokensHeldCaption, padding: const EdgeInsets.fromLTRB(RasqSpacing.page, 0, RasqSpacing.page, RasqSpacing.sm)),
      if (held.isLoading && all == null)
        const Padding(padding: EdgeInsets.all(RasqSpacing.page), child: RasqLoading())
      else if (all != null) ...[
        if (all.items.isEmpty) RasqListTile(key: const ValueKey('tokens.held.empty'), title: l.settingsTokensHeldEmpty, chevron: false),
        for (final g in HeldTokenGroup.values)
          if (all.of(g).isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, 0),
              child: Text(_groupTitle(g), style: RasqTypography.bodySmall.copyWith(fontWeight: FontWeight.w600)),
            ),
            for (final t in all.of(g))
              RasqListTile(
                key: ValueKey('tokens.held.${t.key}'),
                leading: Icon(t.current ? Icons.smartphone : Icons.cloud_outlined),
                title: t.label ?? t.id,
                subtitle: _subtitle(t),
                chevron: false,
                trailing: TextButton(
                  key: ValueKey('tokens.held.revoke.${t.key}'),
                  onPressed: _busy ? null : () => _revoke(t),
                  child: Text(l.settingsTokensHeldRevoke, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ),
              ),
          ],
        for (final p in all.problems)
          Padding(
            padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.xs, RasqSpacing.page, 0),
            child: Text(l.settingsTokensHeldProblem(_groupTitle(p.group), p.message), style: RasqTypography.bodySmall),
          ),
      ] else if (held.hasError)
        Padding(padding: const EdgeInsets.all(RasqSpacing.page), child: Text(l.settingsTokensHeldRevokeFailed('${held.error}'), style: RasqTypography.bodySmall)),
    ]);
  }
}

/// SNS 側の連携アプリ (D-854): API で一覧できればその一覧、できなければ null(案内だけ)。
final snsAppTokensProvider = FutureProvider.autoDispose.family<List<SnsAppToken>?, String>((ref, accountKey) async {
  final session = ref.watch(sessionForAccountProvider(accountKey));
  if (session is! SnsAppTokenSession) return null;
  try {
    final list = await (session as SnsAppTokenSession).appTokens();
    return [...list.where((t) => t.fromRasq), ...list.where((t) => !t.fromRasq)];
  } on UnsupportedError {
    return null;
  }
});

/// 「SNS の連携アプリ」の節 (D-854)。SNS アカウントごとに: 鍵の詳しい画面へ・この端末の鍵を SNS で失効(できる SNS だけ。
/// 失効したらこの端末からログアウト)・API で一覧できれば連携アプリの一覧と失効・SNS の設定の連携アプリへの案内。
class SnsAppsSection extends ConsumerStatefulWidget {
  const SnsAppsSection({super.key});
  @override
  ConsumerState<SnsAppsSection> createState() => _SnsAppsSectionState();
}

class _SnsAppsSectionState extends ConsumerState<SnsAppsSection> {
  bool _busy = false;

  void _say(String text) {
    if (mounted) ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _revokeOwn(AccountSession s) async {
    final l = context.l10n;
    final ok = await ref.read(overlayManagerProvider).showAlert(
          id: 'tokens.sns.revokeOwn',
          title: l.settingsTokensSnsRevokeOwnTitle,
          message: l.settingsTokensSnsRevokeOwnMessage('${s.account}'),
          confirmText: l.settingsTokensHeldRevokeConfirm,
          cancelText: l.settingsTokensHeldCancel,
          destructive: true,
        );
    if (!ok) return;
    final session = ref.read(sessionForAccountProvider(s.account.key));
    if (session is! SnsAppTokenSession) return _say(l.settingsTokensSnsRevokeUnsupported);
    setState(() => _busy = true);
    try {
      await (session as SnsAppTokenSession).revokeOwnToken();
      // SNS で失効させた鍵では、もう何もできない: この端末からログアウトする。
      await ref.read(sessionsProvider.notifier).remove(s.account);
      _say(l.settingsTokensSnsRevokedOwn);
    } on UnsupportedError {
      _say(l.settingsTokensSnsRevokeUnsupported);
    } catch (e) {
      _say(l.settingsTokensHeldRevokeFailed('$e'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _revokeApp(String accountKey, SnsAppToken t) async {
    final l = context.l10n;
    final session = ref.read(sessionForAccountProvider(accountKey));
    if (session is! SnsAppTokenSession) return;
    setState(() => _busy = true);
    try {
      await (session as SnsAppTokenSession).revokeAppToken(t.id);
      _say(l.settingsTokensSnsAppRevoked);
    } on UnsupportedError {
      _say(l.settingsTokensSnsRevokeUnsupported);
    } catch (e) {
      _say(l.settingsTokensHeldRevokeFailed('$e'));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        ref.invalidate(snsAppTokensProvider(accountKey));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final sessions = ref.watch(sessionsProvider).value?.allSessions ?? const <AccountSession>[];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      RasqSectionHeader(title: l.settingsTokensSnsAppsSection),
      RasqCaption(l.settingsTokensSnsAppsCaption, padding: const EdgeInsets.fromLTRB(RasqSpacing.page, 0, RasqSpacing.page, RasqSpacing.sm)),
      for (final s in sessions) ..._account(s),
    ]);
  }

  List<Widget> _account(AccountSession s) {
    final l = context.l10n;
    final key = s.account.key;
    final session = ref.watch(sessionForAccountProvider(key));
    final canRevokeOwn = session is SnsAppTokenSession && s.token.isNotEmpty;
    final apps = canRevokeOwn ? ref.watch(snsAppTokensProvider(key)) : null;
    final settingsUrl = snsAppSettingsUrl(s.account);
    final listed = apps?.value;
    return [
      RasqListTile(
        key: ValueKey('tokens.account.$key'),
        leading: RasqSnsPill(account: s.account, showLabel: false, dotSize: 16),
        title: l.settingsTokensAccountTitle('${s.account}'),
        onTap: () => context.push(Routes.settingsAccountTokens(key)),
      ),
      if (listed != null)
        for (final t in listed)
          RasqListTile(
            key: ValueKey('tokens.snsApp.$key.${t.id}'),
            leading: const Icon(Icons.apps),
            title: t.name ?? l.settingsTokensSnsAppUnnamed,
            subtitle: t.lastUsedAt == null ? null : l.settingsTokensHeldLastUsed(t.lastUsedAt!.toLocal().toString().substring(0, 16)),
            chevron: false,
            trailing: TextButton(
              key: ValueKey('tokens.snsApp.revoke.$key.${t.id}'),
              onPressed: _busy ? null : () => _revokeApp(key, t),
              child: Text(l.settingsTokensSnsAppRevoke, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          )
      else if (apps == null || apps.hasValue)
        Padding(
          padding: const EdgeInsets.fromLTRB(RasqSpacing.page, 0, RasqSpacing.page, 0),
          child: Text(l.settingsTokensSnsAppsUnlisted, key: ValueKey('tokens.snsApps.unlisted.$key'), style: RasqTypography.bodySmall),
        ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page),
        child: Wrap(spacing: RasqSpacing.sm, children: [
          if (canRevokeOwn)
            TextButton(
              key: ValueKey('tokens.sns.revokeOwn.$key'),
              onPressed: _busy ? null : () => _revokeOwn(s),
              child: Text(l.settingsTokensSnsRevokeOwn, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          if (settingsUrl != null)
            TextButton.icon(
              key: ValueKey('tokens.sns.settings.$key'),
              onPressed: () => launchUrl(settingsUrl, mode: LaunchMode.externalApplication),
              icon: const Icon(Icons.open_in_new, size: 16),
              label: Text(l.settingsTokensSnsOpenSettings),
            ),
        ]),
      ),
    ];
  }
}
