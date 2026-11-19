import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../backend/notify_api.dart';
import '../../backend/orgate_client.dart' show OrgateException;
import '../../backend/rasq_account.dart' show orgateAccountProvider;
import '../../backend/rasq_account_page_api.dart';
import '../../l10n/l10n.dart';
import '../../shell/headers.dart';
import 'settings_dsl.dart' show settingsAreaProvider;
import 'token_prefs.dart';

/// RASQ に預けた鍵の様子(SNS アカウントごと)。サーバーがこの機能を閉じていれば null。
final vaultStatusProvider = FutureProvider.autoDispose.family<RasqVaultStatus?, String>((ref, accountKey) async {
  final api = ref.watch(rasqAccountPageApiProvider);
  if (api == null) return null;
  try {
    return await api.vaultStatus(accountKey);
  } catch (_) {
    return null;
  }
});

/// アクセストークンの管理 (D-617)。1 つの画面で見渡す:
///
/// - 「RASQ 向けに別の鍵を使う」(D-618)。
/// - SNS アカウントごと: この端末のログインの鍵、RASQ に預けた鍵(無し / ログインの鍵 / 別の鍵)と、外す・取り直す。
/// - 通知のトークン(RASQ が出す、D-239): この端末のトークンと発行済みの数、**足す**(この端末が未発行なら発行して登録、
///   発行済みなら配下のトークン = マクロ / ASTell 用)、詳しい画面へ。
class TokensScreen extends ConsumerStatefulWidget {
  const TokensScreen({super.key});
  @override
  ConsumerState<TokensScreen> createState() => _TokensScreenState();
}

class _TokensScreenState extends ConsumerState<TokensScreen> {
  bool _busy = false;

  void _say(String text) => ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(text)));

  Future<void> _setSeparate(bool v) async {
    // 初めて触ったときは、2 つのやり方の説明から (D-618)。選んだらそれで決まる。
    final introSeen = (await ref.read(settingsAreaProvider(tokenPrefsArea).future))[tokenIntroSeenKey] == true;
    if (!introSeen) {
      await ensureTokenIntro(ref);
      return;
    }
    await setTokenSeparateMode(ref, v);
  }

  Future<void> _withdraw(String accountKey) async {
    final api = ref.read(rasqAccountPageApiProvider);
    if (api == null) return;
    final l = context.l10n;
    setState(() => _busy = true);
    try {
      await api.withdrawToken(accountKey);
      await recordSeparateKey(ref, accountKey, deposited: false);
      ref.invalidate(vaultStatusProvider(accountKey));
      _say(l.profileEditSnsPostsWithdrawn);
    } on OrgateException catch (e) {
      _say(l.profileEditSnsPostsWithdrawFailed(e.message));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _getSeparate(String accountKey) async {
    final ok = await context.push<bool>(Routes.settingsRasqKey(accountKey));
    ref.invalidate(vaultStatusProvider(accountKey));
    if (ok == true && mounted) _say(context.l10n.settingsTokensSeparateDeposited);
  }

  Future<void> _addNotifyToken(NotifyState s) async {
    final store = ref.read(notifyStoreProvider.notifier);
    final l = context.l10n;
    setState(() => _busy = true);
    try {
      if (s.localTokenId == null) {
        await store.enable(label: notifyPlatform());
        _say(l.settingsNotifyTokenEnabled);
      } else {
        final raw = await store.issueChild(s.localTokenId!, scopes: const ['macro', 'astell'], label: 'macro / astell');
        await Clipboard.setData(ClipboardData(text: raw));
        _say(l.settingsNotifyTokenChildIssued);
      }
    } catch (e) {
      _say(l.settingsNotifyTokenError('$e'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final separate = ref.watch(tokenSeparateModeProvider);
    final separateKeys = ref.watch(separateKeysProvider);
    final sessions = ref.watch(sessionsProvider).value?.allSessions ?? const [];
    final notify = ref.watch(orgateAccountProvider).value == null ? null : ref.watch(notifyStoreProvider);
    return Scaffold(
      appBar: RasqPageHeader(title: l.settingsTokensTitle),
      body: ListView(children: [
        RasqCaption(l.settingsTokensCaption, padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.md, RasqSpacing.page, 0)),
        RasqSwitchListTile(
          key: const ValueKey('tokens.separate'),
          title: l.settingsTokensSeparateTitle,
          subtitle: separate ? l.settingsTokensSeparateOn : l.settingsTokensSeparateOff,
          value: separate,
          onChanged: _busy ? null : _setSeparate,
        ),
        RasqSectionHeader(title: l.settingsTokensSnsSection),
        for (final s in sessions)
          Consumer(builder: (context, ref, _) {
            final key = s.account.key;
            final bluesky = s.account.kind == SnsKind.bluesky;
            final vault = ref.watch(vaultStatusProvider(key));
            final deposited = vault.value?.hasToken ?? false;
            final which = !deposited ? l.settingsTokensVaultNone : (bluesky ? l.settingsTokensVaultBluesky : (separateKeys.containsKey(key) ? l.settingsTokensVaultSeparate : l.settingsTokensVaultLogin));
            return Column(key: ValueKey('tokens.account.$key'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              RasqListTile(
                leading: RasqSnsPill(account: s.account, showLabel: false, dotSize: 16),
                title: '${s.account}',
                subtitle: s.token.isEmpty ? l.settingsTokensLoginNone : l.settingsTokensLoginHere,
                chevron: false,
              ),
              RasqValueListTile(key: ValueKey('tokens.vault.$key'), title: l.settingsTokensVaultTitle, value: vault.isLoading ? '…' : (vault.value == null ? l.settingsTokensVaultUnavailable : which)),
              if (vault.value != null && !bluesky)
                Padding(
                  padding: const EdgeInsets.fromLTRB(RasqSpacing.page, 0, RasqSpacing.page, RasqSpacing.sm),
                  child: Wrap(spacing: RasqSpacing.sm, children: [
                    if (separate) OutlinedButton(key: ValueKey('tokens.getSeparate.$key'), onPressed: _busy ? null : () => _getSeparate(key), child: Text(deposited ? l.settingsTokensRegetSeparate : l.settingsTokensGetSeparate)),
                    if (deposited) TextButton(key: ValueKey('tokens.withdraw.$key'), onPressed: _busy ? null : () => _withdraw(key), child: Text(l.settingsTokensWithdraw, style: TextStyle(color: scheme.error))),
                  ]),
                ),
              const Divider(height: 1),
            ]);
          }),
        RasqSectionHeader(title: l.settingsTokensNotifySection),
        if (notify == null)
          RasqListTile(title: l.settingsNotifyTokenNoAccountTitle, subtitle: l.settingsNotifyTokenNoAccountSubtitle, chevron: false)
        else
          notify.when(
            loading: () => const Padding(padding: EdgeInsets.all(RasqSpacing.page), child: RasqLoading()),
            error: (e, _) => Padding(padding: const EdgeInsets.all(RasqSpacing.page), child: Text(l.settingsNotifyTokenLoadError('$e'), style: RasqTypography.bodySmall)),
            data: (s) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              RasqValueListTile(key: const ValueKey('tokens.notify.local'), title: l.settingsNotifyTokenLocalTokenTitle, value: s.hasLocalToken ? l.settingsNotifyTokenLocalTokenActive : l.settingsNotifyTokenLocalTokenNone),
              RasqValueListTile(title: l.settingsTokensNotifyIssued, value: '${s.tokens.length}'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page, vertical: RasqSpacing.sm),
                child: FilledButton.icon(
                  key: const ValueKey('tokens.notify.add'),
                  onPressed: _busy ? null : () => _addNotifyToken(s),
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(s.hasLocalToken ? l.settingsTokensNotifyAddChild : l.settingsTokensNotifyAdd),
                ),
              ),
            ]),
          ),
        RasqListTile(key: const ValueKey('tokens.notify.detail'), title: l.settingsNotifyTokenTitle, onTap: () => context.push(Routes.settingsNotifyToken)),
        const SizedBox(height: RasqSpacing.xl),
      ]),
    );
  }
}
