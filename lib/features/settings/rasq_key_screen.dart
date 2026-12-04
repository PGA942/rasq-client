import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/providers.dart';
import '../../backend/orgate_client.dart' show OrgateException;
import '../../backend/rasq_account_page_api.dart' show rasqAccountPageApiProvider;
import '../../backend/sns_oauth.dart' show BrokeredOAuthFlow;
import '../../l10n/l10n.dart';
import '../../shell/headers.dart';
import 'token_prefs.dart';

/// RASQ 向けの**別の鍵**を取って預ける画面 (D-618)。「RASQ 向けに別の鍵を使う」モードで、プロフィール編集の
/// 「投稿もアカウントページに出す」を入れたとき / アクセストークンの管理から開く。
///
/// 1. 何が起きるか(今の同意の文面)を見せる。
/// 2. 「ブラウザで許可する」= その SNS の**読むだけの連携**([SnsPlugin.beginReadOnlyAuth]: Misskey は `read:account` /
///    `read:following`、Mastodon は ORGATE O-027 の `purpose: rasq` で `read`)。
/// 3. 戻ったら鍵を受け取り、**同じアカウントか**を確かめてから RASQ サーバーに預ける。ログインの鍵は端末から出ない。
/// 戻り値(pop)= 預けたら true。
class RasqKeyScreen extends ConsumerStatefulWidget {
  const RasqKeyScreen({super.key, required this.accountKey});
  final String accountKey;

  @override
  ConsumerState<RasqKeyScreen> createState() => _RasqKeyScreenState();
}

class _RasqKeyScreenState extends ConsumerState<RasqKeyScreen> {
  BrowserAuthFlow? _flow;
  bool _busy = false;
  String? _error;

  AccountSession? get _session => ref.read(sessionsProvider).value?.allSessions.where((s) => s.account.key == widget.accountKey).firstOrNull;

  Future<void> _start() async {
    final session = _session;
    final l = context.l10n;
    if (session == null) return setState(() => _error = l.profileEditSnsPostsNoLogin);
    final plugin = ref.read(pluginRegistryProvider).plugin(session.pluginId);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final flow = await plugin!.beginReadOnlyAuth(session.account.instance);
      if (flow is! BrowserAuthFlow) throw StateError('unexpected auth flow');
      setState(() => _flow = flow);
      // Mastodon: ブラウザで許可して戻ってきたら(受領証が届いたら)、そのまま確かめる。
      if (flow is BrokeredOAuthFlow) {
        unawaited(flow.receiptArrived.then((_) {
          if (mounted && identical(_flow, flow) && !_busy) _complete();
        }));
      }
      // ブラウザを開くのは待たない(戻ってくるまで、確かめるボタンを押せるように)。
      unawaited(launchUrl(flow.url, mode: LaunchMode.externalApplication).then((ok) {
        if (!ok && mounted) setState(() => _error = l.loginBrowserOpenFailed('${flow.url}'));
      }, onError: (Object e) {
        if (mounted) setState(() => _error = l.loginBrowserOpenFailed('${flow.url}'));
      }));
    } on UnsupportedError {
      setState(() => _error = l.settingsTokensKeyUnsupported);
    } on SnsApiException catch (e) {
      setState(() => _error = e.code.message ?? e.code.display);
    } catch (e) {
      setState(() => _error = l.loginAuthStartFailed('$e'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _complete() async {
    final flow = _flow;
    final session = _session;
    final api = ref.read(rasqAccountPageApiProvider);
    if (flow == null || session == null || api == null) return;
    final l = context.l10n;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await flow.complete();
      // 別のアカウントで許可していたら預けない(取った鍵は捨てる)。
      if (!sameSnsAccount(result.session.account, session.account)) {
        setState(() => _error = l.settingsTokensKeyWrongAccount('${result.session.account}', '${session.account}'));
        return;
      }
      if (!mounted) return;
      final container = ProviderScope.containerOf(context, listen: false);
      await api.depositToken(widget.accountKey, result.session.token);
      await writeSeparateKey(container, widget.accountKey, deposited: true, tokenName: result.session.tokenName);
      if (mounted) Navigator.of(context).pop(true);
    } on OrgateException catch (e) {
      setState(() => _error = l.profileEditSnsPostsDepositFailed(e.message));
    } on SnsApiException catch (e) {
      setState(() => _error = e.code.message ?? e.code.display);
    } catch (e) {
      setState(() => _error = l.loginAuthCheckFailed(e is StateError ? e.message : '$e'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    // セッションを読み終えたら作り直す。
    ref.watch(sessionsProvider);
    final session = _session;
    final account = session?.account.toString() ?? widget.accountKey;
    return Scaffold(
      appBar: RasqPageHeader(title: l.settingsTokensKeyTitle),
      body: ListView(padding: const EdgeInsets.all(RasqSpacing.page), children: [
        Text(l.settingsTokensKeyLead(account), style: RasqTypography.body),
        const SizedBox(height: RasqSpacing.md),
        // 今の同意の文面 (D-618: 分けるモードでは今の文面のまま)。
        Container(
          padding: const EdgeInsets.all(RasqSpacing.md),
          decoration: BoxDecoration(color: scheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(RasqSizes.radiusSm)),
          child: Text(l.profileEditSnsPostsTokenConsentMessage(account).replaceAll('**', ''), style: RasqTypography.bodySmall),
        ),
        const SizedBox(height: RasqSpacing.lg),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: RasqSpacing.md),
            child: Text(_error!, key: const ValueKey('rasqKey.error'), style: RasqTypography.bodySmall.copyWith(color: RasqColors.danger)),
          ),
        if (_busy) const Padding(padding: EdgeInsets.only(bottom: RasqSpacing.md), child: RasqLoading()),
        FilledButton(key: const ValueKey('rasqKey.start'), onPressed: _busy || session == null ? null : _start, child: Text(l.settingsTokensKeyStart)),
        if (_flow != null) ...[
          const SizedBox(height: RasqSpacing.sm),
          Text(_flow!.hint, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
          const SizedBox(height: RasqSpacing.sm),
          OutlinedButton(key: const ValueKey('rasqKey.complete'), onPressed: _busy ? null : _complete, child: Text(l.settingsTokensKeyComplete)),
        ],
      ]),
    );
  }
}

/// 同じ SNS アカウントか(種類・サーバー・ハンドル、大文字小文字は見ない)。
bool sameSnsAccount(AccountId a, AccountId b) => a.kind == b.kind && a.instance.toLowerCase() == b.instance.toLowerCase() && a.handle.toLowerCase() == b.handle.toLowerCase();
