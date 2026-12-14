import '../backend/oauth_return.dart';
import 'rasq_open_link.dart';
import 'share_in.dart';
import '../features/guest/bundle_qr.dart' show bundleAccountsOfQr, bundleQrLinkHost;
import '../features/rai/rai_redirect.dart' show raiRedirectLimit;
import 'router.dart';
import '../features/settings/email_link_screen.dart' show emailLinkDeepLinkLocation;

/// 外から来た `rasq://` のリンク (D-456): Central の Web のページ(AsTell ルームの公開ページ / RASQ アカウントページ /
/// カスタムプラグインの招待、rasq-central S-092)の「アプリで開く」のチップ。
///
/// - AsTell ルーム: `rasq://astell/<UUID か共有 URL の Base58 コード>` → `/astell/<ref>`([AstellOpenScreen])。
/// - RASQ アカウント: `rasq://account/<handle>` → `/rasq/<handle>`。
/// - RASQ の投稿 (D-935、Web クライアント(Lite)のヘッダーの「アプリで開く」): `rasq://post/<UUID>` → `/rasq-post/<id>`。
/// - カスタムプラグインの招待: `rasq://custom-invite/<code>` → `/custom/invite/<code>`。
/// - 複数アカウントの QR の目次 (D-838): `rasq://bundle?a=<kind:instance:handle>&a=…` → `/bundle-qr?a=…`。
/// - 文字だけの共有のリンク (D-646): `rasq://open#…` → `/open#…`。
/// - メールの確認リンク (D-856、ORGATE O-029): `rasq://auth/email?p=…&e=…&t=…` → `/auth/email#…`。
/// - Mastodon の連携の戻り (D-593): `rasq://oauth?state=…&receipt=…`。動いているアプリでは `installOAuthReturnListener` が
///   ルーターより先に受ける(画面は変えない)。アプリが閉じていて、このリンクで起動したときだけここへ来る: 待っている連携は
///   もう無いので、受領証は捨ててホームへ(ログインしていなければ入口へ)。
///
/// Android は intent-filter にこれらの host だけを載せる(ほかの `rasq://` は受けない。AndroidManifest.xml)。
/// iOS は `rasq` の scheme ごと届くので、ここで知らない host は null(ルーターがホームへ)。形の合わない値は
/// その種類の入口(VC / ホーム / カスタムプラグイン)へ寄せ、画面には渡さない。
/// Web クライアント(Central の `/app/`、path の URL)はこれと同じアプリの中の場所(`/app/astell/<code>` など)を直接開く。
const rasqLinkScheme = 'rasq';
const astellLinkHost = 'astell';
const accountLinkHost = 'account';
const customInviteLinkHost = 'custom-invite';
const postLinkHost = 'post';

final _roomRef = RegExp(r'^[0-9A-Za-z-]{1,64}$');
final _handle = RegExp(r'^@?([A-Za-z0-9_.-]{1,64})$');
final _inviteCode = RegExp(r'^[A-Za-z0-9]{4,32}$');
final _postId = RegExp(r'^[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}$');

/// AsTell ルームの参照(UUID か Base58 コード)として受けるか。
bool isAstellRoomRef(String s) => _roomRef.hasMatch(s);

/// `rasq://…` → アプリの中の場所。このファイルの扱う host でなければ null。
String? rasqDeepLinkLocation(Uri uri) {
  if (uri.scheme != rasqLinkScheme) return null;
  final first = uri.pathSegments.where((s) => s.isNotEmpty).firstOrNull ?? '';
  switch (uri.host) {
    case 'rai':
      final text = uri.queryParameters['text'] ?? '';
      final mode = uri.queryParameters['mode'] ?? 'assistant';
      if (text.length > raiRedirectLimit || !{'assistant', 'instruction'}.contains(mode) || first.isNotEmpty) return Routes.home;
      return Uri(path: Routes.rai, queryParameters: {'ask': '1', 'mode': mode, if (text.isNotEmpty) 'text': text}).toString();
    case astellLinkHost:
      return isAstellRoomRef(first) ? Routes.astellRoom(first) : Routes.vc;
    case accountLinkHost:
      final m = _handle.firstMatch(first);
      return m == null ? Routes.home : Routes.rasqAccount(m.group(1)!);
    case postLinkHost:
      return _postId.hasMatch(first) ? Routes.rasqPost(first.toLowerCase()) : Routes.home;
    case customInviteLinkHost:
      return _inviteCode.hasMatch(first) ? Routes.customInvite(first) : Routes.customPlugins;
    // 複数アカウントの QR の目次 (D-838): 形の合うアカウントだけを一覧へ。1 つも無ければホーム。
    case bundleQrLinkHost:
      final accounts = bundleAccountsOfQr(uri.toString());
      return accounts.isEmpty ? Routes.home : Uri(path: Routes.bundleQr, queryParameters: {'a': [for (final a in accounts) a.key]}).toString();
    case 'auth':
      return first == 'email' ? emailLinkDeepLinkLocation(uri) : Routes.home;
    case openLinkHost:
      final target = RasqOpenTarget.parse(uri.fragment);
      return target == null ? Routes.home : '${Routes.openLink}#${target.fragment}';
    case oauthLinkHost:
      pendingOAuthReceipts.deliverLink(uri);
      return Routes.home;
    // ほかのアプリからの共有 (D-698、iOS の共有の拡張): アプリが閉じていて、このリンクで起動したときだけここへ来る
    // (動いているアプリでは installShareInListener がルーターより先に受ける)。コンポーザーはホームの上に開く。
    case shareLinkHost:
      shareInInbox.deliverLink(uri);
      return Routes.home;
  }
  return null;
}

/// カスタムプラグインの招待リンク (D-456): Central の `/custom/invite/<code>`(rasq-central S-092)。開くと
/// 「Web クライアントで開く」/「アプリで開く」のチップのページ。招待コードだけより、SNS やメッセージに貼りやすい。
/// Central の起点のパス(`/api/v1` など)は捨て、オリジンの直下に置く。
String centralCustomInviteUrl(Uri central, String code) =>
    Uri(scheme: central.scheme, host: central.host, port: central.hasPort ? central.port : null, pathSegments: ['custom', 'invite', code]).toString();
