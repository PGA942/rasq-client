import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rasq_design/rasq_design.dart';

import '../../app/router.dart';
import '../../backend/account_security_api.dart';
import '../../backend/orgate_client.dart' show OrgateException;
import '../../backend/rasq_account.dart' show orgateAccountProvider;
import '../../shell/headers.dart' show RasqPageHeader;
import 'account_security_screen.dart' show AccountResetPrefill;
import '../../l10n/l10n.dart';

/// メールの確認リンク (D-856〜D-858、ORGATE O-029)。
///
/// ORGATE の着地点 `/auth/email/open#p=…&e=…&t=…` の「アプリで開く」→ `rasq://auth/email?p=…&e=…&t=…`、
/// 「Web 版で開く」→ `<Web 版>/auth/email#p=…&e=…&t=…`。どちらもアプリの中では `/auth/email#…` に着く
/// (トークンはフラグメントに入れ、Web 版でもサーバーへは送らない。使い切りで、有効なのは数分)。
///
/// - `verify`(メールの確認): ログインしていれば開いたときにそのまま確かめる。
/// - `reset`(パスワードの再設定): 再設定の画面へ、メールとコードを入れて渡す。
/// - ほか(ログインの 2 段階目・操作の確認など): コードを見せてコピーできる(開いている画面のコードの欄に貼れる)。
class EmailLink {
  const EmailLink({required this.purpose, required this.email, required this.token});
  final String purpose;
  final String email;
  final String token;

  static final _token = RegExp(r'^[1-9A-HJ-NP-Za-km-z]{20,64}$');
  static final _purpose = RegExp(r'^[a-z0-9]{1,16}$');

  /// `p=…&e=…&t=…`(フラグメントかクエリ)。形が合わなければ null。
  static EmailLink? parse(String query) {
    final Map<String, String> q;
    try {
      q = Uri.splitQueryString(query);
    } catch (_) {
      return null;
    }
    final p = q['p'] ?? '', e = q['e'] ?? '', t = q['t'] ?? '';
    if (!_purpose.hasMatch(p) || !e.contains('@') || e.length > 320 || !_token.hasMatch(t)) return null;
    return EmailLink(purpose: p, email: e, token: t);
  }

  String get fragment => Uri(queryParameters: {'p': purpose, 'e': email, 't': token}).query;
}

/// `rasq://auth/email?p=…&e=…&t=…` → `/auth/email#…`。形が合わなければ設定のアカウントの画面へ。
String emailLinkDeepLinkLocation(Uri uri) {
  final link = EmailLink.parse(uri.query);
  return link == null ? '${Routes.settings}/security' : '${Routes.emailLink}#${link.fragment}';
}

String? _webStartFragment;

/// Web 版の起動時に `#` の後ろを控える(`usePathUrlStrategy` は `#` の後ろを捨てる)。控えたらアドレス欄からは消える。
void captureEmailLinkFragment() {
  if (kIsWeb && Uri.base.path.endsWith(Routes.emailLink) && Uri.base.fragment.isNotEmpty) _webStartFragment = Uri.base.fragment;
}

/// ルーターが `#` の無い `/auth/email` を受けたときの行き先(Web 版の起動時だけ、1 度だけ)。
String? emailLinkStartLocation(Uri location) {
  final fragment = _webStartFragment;
  if (fragment == null || location.fragment.isNotEmpty || EmailLink.parse(fragment) == null) return null;
  _webStartFragment = null;
  return '${Routes.emailLink}#$fragment';
}

enum _VerifyState { idle, running, done, failed, signedOut }

class EmailLinkScreen extends ConsumerStatefulWidget {
  const EmailLinkScreen({super.key, required this.fragment});
  final String fragment;

  @override
  ConsumerState<EmailLinkScreen> createState() => _EmailLinkScreenState();
}

class _EmailLinkScreenState extends ConsumerState<EmailLinkScreen> {
  late final EmailLink? _link = EmailLink.parse(widget.fragment);
  _VerifyState _state = _VerifyState.idle;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (_link?.purpose == 'verify') WidgetsBinding.instance.addPostFrameCallback((_) => _verify());
  }

  Future<void> _verify() async {
    final link = _link;
    if (link == null || !mounted) return;
    final api = ref.read(accountSecurityApiProvider);
    final signedIn = ref.read(orgateAccountProvider).value != null;
    if (api == null || !signedIn) {
      setState(() => _state = _VerifyState.signedOut);
      return;
    }
    setState(() {
      _state = _VerifyState.running;
      _error = null;
    });
    try {
      await api.verifyEmail(link.token);
      if (mounted) setState(() => _state = _VerifyState.done);
    } on OrgateException catch (e) {
      if (mounted) {
        setState(() {
          _state = _VerifyState.failed;
          _error = accountSecurityMessage(e);
        });
      }
    }
  }

  void _copy() {
    final link = _link;
    if (link == null) return;
    Clipboard.setData(ClipboardData(text: link.token));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(context.l10n.emailLinkCopied)));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final link = _link;
    final scheme = Theme.of(context).colorScheme;
    final caption = RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant);
    Widget pad(Widget child) => Padding(padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, RasqSpacing.xs), child: child);
    final children = <Widget>[];
    if (link == null) {
      children.add(RasqNotice.warning(key: const ValueKey('emailLink.invalid'), text: l.emailLinkInvalid));
    } else {
      children.add(pad(Text(link.email, key: const ValueKey('emailLink.email'), style: Theme.of(context).textTheme.titleMedium)));
      switch (link.purpose) {
        case 'verify':
          children.add(switch (_state) {
            _VerifyState.idle || _VerifyState.running => pad(Row(children: [
                const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                const SizedBox(width: RasqSpacing.sm),
                Expanded(child: Text(l.emailLinkVerifying)),
              ])),
            _VerifyState.done => RasqNotice(key: const ValueKey('emailLink.verified'), text: l.emailLinkVerified),
            _VerifyState.signedOut => RasqNotice.warning(key: const ValueKey('emailLink.signedOut'), text: l.emailLinkSignedOut),
            _VerifyState.failed => RasqNotice.warning(key: const ValueKey('emailLink.failed'), text: _error ?? l.emailLinkFailed),
          });
          if (_state == _VerifyState.failed) {
            children.add(pad(Align(alignment: Alignment.centerLeft, child: OutlinedButton(key: const ValueKey('emailLink.retry'), onPressed: _verify, child: Text(l.emailLinkRetry)))));
          }
          if (_state == _VerifyState.done) {
            children.add(pad(Align(
              alignment: Alignment.centerLeft,
              child: FilledButton(key: const ValueKey('emailLink.toSecurity'), onPressed: () => context.go('${Routes.settings}/security'), child: Text(l.emailLinkToSecurity)),
            )));
          }
        case 'reset':
          children.add(pad(Text(l.emailLinkResetLead, style: caption)));
          children.add(pad(Align(
            alignment: Alignment.centerLeft,
            child: FilledButton(
              key: const ValueKey('emailLink.toReset'),
              // コードは URL に載せず extra で渡す(Web 版のアドレス欄・履歴に残さない)。
              onPressed: () => context.push(Uri(path: '${Routes.settings}/account-reset', queryParameters: {'email': link.email}).toString(), extra: AccountResetPrefill(code: link.token)),
              child: Text(l.emailLinkToReset),
            ),
          )));
        default:
          children.add(pad(Text(l.emailLinkOtherLead, style: caption)));
      }
      // どの用途でも、コードは見せてコピーできる(アプリの別の画面・別の端末のコードの欄に貼れる)。
      children.add(pad(Text(l.emailLinkCodeLabel, style: caption)));
      children.add(pad(SelectableText(link.token, key: const ValueKey('emailLink.code'), style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()], letterSpacing: 1))));
      children.add(pad(Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(key: const ValueKey('emailLink.copy'), onPressed: _copy, icon: const Icon(Icons.copy_rounded, size: 18), label: Text(l.emailLinkCopy)),
      )));
    }
    return Scaffold(
      appBar: RasqPageHeader(title: l.emailLinkTitle),
      body: ListView(padding: const EdgeInsets.only(bottom: RasqSpacing.xl), children: children),
    );
  }
}
