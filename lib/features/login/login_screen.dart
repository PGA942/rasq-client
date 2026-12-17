import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart' show AccountSession;

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../backend/orgate_client.dart' show OrgateException;
import '../../backend/rasq_account_page_api.dart';
import '../../session/sns_share.dart' show snsShareProvider, snsShareWaitingProvider;
import '../child_safe/child_safe_providers.dart' show childGateProvider;
import '../rai/rai_overlay.dart';
import '../rai/rai_providers.dart';
import '../../l10n/l10n.dart';
import '../../shell/window_controls.dart';

/// ログイン (マルチPDS). Wireframe: BlueSky / Misskey / mixi2 / Mastodon /
/// サービスを探してログイン + Raiのインストラクチャ.
/// Misskey (MiAuth) と Mastodon (OAuth ブローカー経由, D-135) が有効。
/// BlueSky / mixi2 はまだプラグインが無いので理由を出して止める。
class LoginScreen extends ConsumerWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final hasSessions = ref.watch(sessionsProvider).value?.isLoggedIn ?? false;
    // SNS のアクセストークンの端末間共有 (D-322): 元の端末の承認を待っていて、共有されたログインを取り込んだら TL へ
    // (この画面がいちばん上のときだけ。個別の SNS のログイン画面を開いている途中では動かさない)。
    ref.listen(snsShareProvider.select((v) => v.joins), (prev, next) {
      if (next > (prev ?? 0) && context.mounted && (ModalRoute.of(context)?.isCurrent ?? true)) context.go(Routes.home);
    });

    return Scaffold(
      appBar: AppBar(
        // 戻る (D-422): SNS にまだ入っていなくても出す。戻る先が無ければ(RASQ アカウントのログインから `go` で来た)RASQ アカウントの入口へ
        // (別の RASQ アカウントで入り直す / 新しく作る / SNS アカウントだけで使う)。
        leadingWidth: windowAwareLeadingWidth(context), leading: AvoidWindowControls(child: IconButton(key: const ValueKey('login.back'), icon: const Icon(Icons.arrow_back_ios_new, size: 18), tooltip: context.l10n.loginBack, onPressed: () => popOr(context, hasSessions ? Routes.home : Routes.onboarding))),
        automaticallyImplyLeading: false,
        title: Text(context.l10n.loginTitle),
        centerTitle: false,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.xl),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Padding(padding: EdgeInsets.only(top: RasqSpacing.xl, bottom: RasqSpacing.sm), child: Center(child: RasqLogo(height: 44))),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: RasqSpacing.md),
              child: Text(context.l10n.loginPluginLoadNote,
                  style: RasqTypography.bodySmall.copyWith(color: scheme.onSurfaceVariant), textAlign: TextAlign.center),
            ),
            // チャイルドセーフ (D-307): 保護者が SNS アカウントの追加を止めていれば、そう伝える(ルーターも先へ進ませない)。
            if (!ref.watch(childGateProvider).canAddAccounts)
              Text(context.l10n.loginChildSafeBlocked, key: const ValueKey('childSafe.login.blocked'), style: RasqTypography.bodySmall.copyWith(color: scheme.error), textAlign: TextAlign.center),
            // 既存の RASQ アカウントへログインした端末 (D-316): そのアカウントの SNS アカウントのうち、まだこの端末で入っていないもの。
            const _BundleAccounts(),
            // SNS のアクセストークンの端末間共有 (D-319): 元の端末の承認を待っている間の案内(ログインボタンはそのまま使える)。
            if (ref.watch(snsShareWaitingProvider)) const _ShareWaiting(),
            // メールのリンクで「承認する(SNS はこの端末でログインし直す)」になった (D-422)。
            if (ref.watch(snsShareProvider.select((v) => v.status?.approvedWithoutSharing ?? false)))
              Container(
                key: const ValueKey('login.shareDeviceOnly'),
                margin: const EdgeInsets.only(top: RasqSpacing.sm),
                padding: const EdgeInsets.all(RasqSpacing.sm),
                decoration: BoxDecoration(color: scheme.primary.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12)),
                child: Row(children: [
                  Icon(Icons.verified_user_outlined, color: scheme.primary),
                  const SizedBox(width: RasqSpacing.sm),
                  Expanded(child: Text(context.l10n.loginShareDeviceOnly, style: RasqTypography.bodySmall)),
                ]),
              ),
            const SizedBox(height: RasqSpacing.lg),
            SnsServiceButton(kind: SnsKind.bluesky, label: context.l10n.loginWithBluesky, onTap: () => context.push(Routes.loginBluesky)),
            SnsServiceButton(kind: SnsKind.misskey, label: context.l10n.loginWithMisskey, onTap: () => context.push(Routes.loginMisskey)),
            // mixi2 (D-206): サンプルプラグイン(API 申請前はダミーモード)。
            SnsServiceButton(kind: SnsKind.mixi2, label: context.l10n.loginWithMixi2, external: true, onTap: () => context.push(Routes.loginMixi2)),
            SnsServiceButton(kind: SnsKind.mastodon, label: context.l10n.loginWithMastodon, onTap: () => context.push(Routes.loginMastodon)),
            const SizedBox(height: RasqSpacing.sm),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: scheme.onSurface, foregroundColor: scheme.surface, minimumSize: const Size.fromHeight(44)),
              // 探す画面 (D-414): 画像 / 人 / RAi から、合うサーバーと RASQ リストを探す。
              onPressed: () => context.push(Routes.snsDiscover),
              child: Text(context.l10n.loginDiscover),
            ),
            const Spacer(),
            if (!rasqUltraLowResource) OutlinedButton.icon(
              // RAi インストラクション (D-179): 入力欄付きのバーを出す(このページのまま)。
              onPressed: () => showRai(ref, mode: RaiMode.instruction, asking: true),
              icon: const Icon(Icons.smart_toy_outlined),
              label: Text(context.l10n.loginRaiInstruction),
            ),
            const SizedBox(height: RasqSpacing.lg),
          ]),
        ),
      ),
    );
  }
}

/// 戻る (D-422): 戻れる画面があれば戻り、無ければ(`go` で来た / 通知・リンクから開いた)[fallback] へ。
void popOr(BuildContext context, String fallback) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(fallback);
  }
}

/// 元の端末の承認を待っている間の案内 (D-319 → D-422): 開いている端末が無くても、確認済みのメールのリンクから承認できる。
class _ShareWaiting extends ConsumerStatefulWidget {
  const _ShareWaiting();

  @override
  ConsumerState<_ShareWaiting> createState() => _ShareWaitingState();
}

class _ShareWaitingState extends ConsumerState<_ShareWaiting> {
  bool _busy = false;
  String? _note;

  Future<void> _sendMail() async {
    setState(() => _busy = true);
    String note;
    try {
      final to = await ref.read(snsShareProvider.notifier).requestEmailApproval();
      final l = appL10n;
      note = to == null ? l.loginShareMailUnavailable : (to.isEmpty ? l.loginShareMailSentVerified : l.loginShareMailSent(to));
    } on OrgateException catch (e) {
      note = switch (e.serverCode == 'no_verified_email' ? 'no_verified_email' : e.code.code) {
        'no_verified_email' => appL10n.loginShareMailNoVerified,
        '429' => appL10n.loginShareMailTooMany,
        '501' => appL10n.loginShareMailNotSupported,
        _ => appL10n.loginShareMailFailed(e.code.code),
      };
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _note = note;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      key: const ValueKey('login.shareWaiting'),
      margin: const EdgeInsets.only(top: RasqSpacing.sm),
      padding: const EdgeInsets.all(RasqSpacing.sm),
      decoration: BoxDecoration(color: scheme.primary.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.devices_outlined, color: scheme.primary),
          const SizedBox(width: RasqSpacing.sm),
          Expanded(child: Text(context.l10n.loginShareWaiting, style: RasqTypography.bodySmall)),
        ]),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            key: const ValueKey('login.shareEmail'),
            onPressed: _busy ? null : _sendMail,
            icon: const Icon(Icons.mail_outline, size: 18),
            label: Text(context.l10n.loginShareMailButton),
          ),
        ),
        if (_note != null) Text(_note!, key: const ValueKey('login.shareEmailNote'), style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
      ]),
    );
  }
}

/// いまの RASQ アカウントのバンドル(Central にある SNS アカウント)のうち、この端末でまだそのアカウントに入っていないもの (D-316)。
/// 押すと、この端末にログインがあればそのまま入れ、無ければその SNS のログイン画面(サーバーを入れた状態)へ。
class _BundleAccounts extends ConsumerWidget {
  const _BundleAccounts();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final links = ref.watch(currentBundleLinksProvider).value ?? const <RasqSnsLink>[];
    final state = ref.watch(sessionsProvider).value;
    final mine = {for (final s in state?.sessions ?? const <AccountSession>[]) s.account.key};
    final onDevice = {for (final s in state?.allSessions ?? const <AccountSession>[]) s.account.key};
    final pending = [for (final l in links) if (!mine.contains(l.accountKey)) l];
    if (pending.isEmpty) return const SizedBox.shrink();
    final handle = ref.watch(currentRasqAccountProvider)?.handle;
    Future<void> open(RasqSnsLink l) async {
      if (onDevice.contains(l.accountKey)) {
        await ref.read(rasqAccountsProvider.notifier).addSessionKey(l.accountKey);
        return;
      }
      final t = l.tile;
      final host = Uri.encodeQueryComponent(t.instance);
      context.push(switch (t.kind) {
        'misskey' => '${Routes.loginMisskey}?host=$host',
        'mastodon' => '${Routes.loginMastodon}?host=$host',
        'bluesky' => Routes.loginBluesky,
        'mixi2' => Routes.loginMixi2,
        _ => Routes.loginMisskey,
      });
    }

    return Container(
      key: const ValueKey('login.bundle'),
      margin: const EdgeInsets.only(top: RasqSpacing.sm),
      padding: const EdgeInsets.all(RasqSpacing.sm),
      decoration: BoxDecoration(border: Border.all(color: scheme.outlineVariant), borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(handle == null || handle.isEmpty ? context.l10n.loginBundleTitleThis : context.l10n.loginBundleTitle(handle), style: RasqTypography.bodySmall.copyWith(fontWeight: FontWeight.w700)),
        Text(context.l10n.loginBundleHint, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 168),
          child: ListView(shrinkWrap: true, children: [
            for (final l in pending)
              InkWell(
                key: ValueKey('login.bundle.${l.accountKey}'),
                onTap: () => open(l),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(children: [
                    Expanded(child: Text('${l.tile.label}  @${l.tile.handle}@${l.tile.instance}', style: RasqTypography.bodySmall, overflow: TextOverflow.ellipsis)),
                    Text(onDevice.contains(l.accountKey) ? context.l10n.loginBundleUse : context.l10n.loginBundleLogin, style: RasqTypography.bodySmall.copyWith(color: scheme.primary)),
                  ]),
                ),
              ),
          ]),
        ),
      ]),
    );
  }
}

/// 入口のボタン(丸いアイコン + 中央の文言 + 右の矢印)。SNS ごとのログイン(オンボーディング v2 の ③ でも使う)と、
/// 「SNS サービスを探す」の入口 (D-554) で同じ見た目にする。左の丸は 32px で揃える: SNS は [RasqSnsMark](ロゴ、D-555)、
/// それ以外は [icon](地は文字色、中は面の色)か [leading](RAi のアイコンなど、そのまま置く)。
class SnsServiceButton extends StatelessWidget {
  const SnsServiceButton({super.key, this.kind, required this.label, required this.onTap, this.external = false, this.icon, this.leading})
      : assert(kind != null || icon != null || leading != null);
  final SnsKind? kind;
  final String label;

  /// null = 押せない(薄く出す)。
  final VoidCallback? onTap;
  final bool external;
  final IconData? icon;
  final Widget? leading;

  /// 左の丸の大きさ。
  static const double iconSize = 32;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = onTap == null ? scheme.onSurface.withValues(alpha: 0.38) : scheme.onSurface;
    final Widget mark = leading != null
        ? SizedBox.square(dimension: iconSize, child: Center(child: leading))
        : kind != null
            // SNS はロゴ(ロゴの無い SNS は色の丸に頭文字、D-555)。
            ? RasqSnsMark(kind: kind!, size: iconSize)
            : Container(
                width: iconSize,
                height: iconSize,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                alignment: Alignment.center,
                child: Icon(icon, size: 18, color: scheme.surface),
              );
    return Padding(
      padding: const EdgeInsets.only(bottom: RasqSpacing.md),
      child: Semantics(
        button: true,
        enabled: onTap != null,
        label: label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            customBorder: const StadiumBorder(),
            child: Container(
              height: 48,
              decoration: BoxDecoration(border: Border.all(color: color, width: 1.5), borderRadius: BorderRadius.circular(24)),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(children: [
                mark,
                // 長い文言は縮めて 1 行に収める(探す画面の入口は文が長い)。
                Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: TextStyle(fontSize: 17, color: color))))),
                Icon(external ? Icons.north_east : Icons.chevron_right, color: color),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
