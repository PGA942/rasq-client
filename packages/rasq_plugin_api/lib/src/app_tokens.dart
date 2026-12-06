import 'package:rasq_models/rasq_models.dart';

import 'dev_sns_base.dart' show snsUri;

/// SNS に残っている、この利用者のアクセストークン 1 つ(連携アプリ、D-852)。
class SnsAppToken {
  const SnsAppToken({required this.id, this.name, this.createdAt, this.lastUsedAt, this.permissions = const [], this.current = false});

  /// SNS のトークンの id([SnsAppTokenSession.revokeAppToken] に渡す)。
  final String id;

  /// 連携アプリの名前(SNS が持っていれば)。
  final String? name;
  final DateTime? createdAt;
  final DateTime? lastUsedAt;
  final List<String> permissions;

  /// いまこのセッションが使っている鍵。消すとこの端末のログインも切れる。
  final bool current;

  /// RASQ が作った鍵らしいか(名前に RASQ を含む)。RASQ 由来のものを先に並べるのに使う(消せるのはどれも同じ)。
  bool get fromRasq => (name ?? '').toLowerCase().contains('rasq');
}

/// SNS 側の連携アプリ / アクセストークンを扱えるセッション (D-852)。対応しているプラグインのセッションだけが実装する
/// ([AchievementSession] と同じ、任意の口)。
///
/// SNS ごとの違い:
/// - Misskey: 一覧(`i/apps`)と id での失効(`i/revoke-token` の `tokenId`)は**本家では Web の画面のトークンだけ**
///   (`secure`)。MiAuth の鍵では断られるので、[appTokens] は [UnsupportedError] になり、ホストは SNS の設定へ案内する。
///   許しているサーバー(派生版など)では一覧して消せる。自分の鍵の失効(`i/revoke-token` の `token`)は新しい版なら通る。
/// - Mastodon: 認可済みアプリを一覧する API は無い。鍵の失効(`POST /oauth/revoke`)はアプリの client_secret が要る
///   (ORGATE のブローカーが持つ)。wasm のプラグインの契約にも口が無いので、いまは案内だけ。
/// - Bluesky: ログインはアプリパスワード / OAuth のセッション。SNS の設定(アプリパスワード)へ案内する。
abstract interface class SnsAppTokenSession {
  /// SNS に残っているこの利用者のアクセストークン。API で一覧できなければ [UnsupportedError]。
  Future<List<SnsAppToken>> appTokens();

  /// [id] のトークンを SNS で失効させる。できなければ [UnsupportedError]。
  Future<void> revokeAppToken(String id);

  /// このセッションの鍵(この端末のログインの鍵)を SNS で失効させる。できなければ [UnsupportedError]。
  /// 失効したあとは、このセッションでは何も呼べない(ホストがログアウト扱いにする)。
  Future<void> revokeOwnToken();
}

/// SNS の設定の「連携アプリ」(認可済みのアプリ / アクセストークン)のページ。API で一覧・失効できないときの案内に使う。
/// 分からない SNS は null。
Uri? snsAppSettingsUrl(AccountId account) => switch (account.kind) {
      SnsKind.misskey => snsUri(account.instance, '/settings/apps'),
      SnsKind.mastodon => snsUri(account.instance, '/oauth/authorized_applications'),
      SnsKind.bluesky => Uri.parse('https://bsky.app/settings/app-passwords'),
      _ => null,
    };
