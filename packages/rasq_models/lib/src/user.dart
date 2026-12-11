import 'package:meta/meta.dart';

import 'account.dart';

/// Presence flags rendered on avatars (LIVE / VC中).
enum UserPresence { none, inVc, live }

/// RASQ account verification tier, rendered as a badge next to the display
/// name (`RasqVerifiedBadge`). Issued by the RASQ account server, not by the
/// SNS plugin — SNS adapters leave it [none]; the host fills it in once the
/// RASQ account ↔ SNS account link (第二期) exists.
enum UserVerification { none, person, company, government }

@immutable
class UserSummary {
  const UserSummary({
    required this.id,
    required this.account,
    required this.displayName,
    this.avatarUrl,
    this.bio,
    this.presence = UserPresence.none,
    this.verification = UserVerification.none,
    this.emojis = const {},
    this.isBot = false,
    this.isCat = false,
    this.avatarDecorations = const [],
  });

  /// Plugin-scoped stable id (DID / Misskey id …).
  final String id;
  final AccountId account;
  final String displayName;
  final Uri? avatarUrl;
  final String? bio;
  final UserPresence presence;
  final UserVerification verification;

  /// 名前に使っている絵文字(ショートコード → 画像の URL、D-560)。Misskey のリモートの人の `emojis` / Mastodon の `emojis` など、
  /// 閲覧中のサーバーの絵文字の一覧には無いもの(認証マークの絵文字など)。無ければ空。
  final Map<String, Uri> emojis;

  /// Bot のアカウント(Misskey の `isBot`、Mastodon の `bot`)。AntiCarryMode (D-711) が使う。
  final bool isBot;

  /// Cat のアカウント(Misskey の `isCat`、D-891)。アイコンに猫耳、本文は猫の話し方(な → にゃ)。Misskey だけ。
  final bool isCat;

  /// アイコンフレーム(Misskey の `avatarDecorations`、D-892)。アイコンの上に重ねる画像。無ければ空。
  final List<AvatarDecoration> avatarDecorations;

  String get handle => account.handle;

  /// Store key: `kind:instance:id`.
  String get key => '${account.kind.name}:${account.instance}:$id';

  @override
  bool operator ==(Object other) => other is UserSummary && other.key == key;

  @override
  int get hashCode => key.hashCode;
}

/// アイコンフレーム 1 つ (D-892、Misskey の `avatarDecorations` の 1 件)。画像はアイコンの 2 倍の大きさで真ん中に重ね、
/// [angle](回転、1 = 1 周)・[flipH](左右反転)・[offsetX] / [offsetY](アイコンの一辺に対するずれ)を当てる。
@immutable
class AvatarDecoration {
  const AvatarDecoration({required this.url, this.id, this.angle = 0, this.flipH = false, this.offsetX = 0, this.offsetY = 0});
  final String? id;
  final Uri url;
  final double angle;
  final bool flipH;
  final double offsetX;
  final double offsetY;

  Map<String, Object?> toJson() => {'id': ?id, 'url': url.toString(), if (angle != 0) 'angle': angle, if (flipH) 'flipH': true, if (offsetX != 0) 'offsetX': offsetX, if (offsetY != 0) 'offsetY': offsetY};

  /// `{id, url, angle, flipH, offsetX, offsetY}` の並び(http(s) の URL のものだけ。8 つまで)。
  static List<AvatarDecoration> listFrom(Object? v) {
    if (v is! List) return const [];
    final out = <AvatarDecoration>[];
    for (final e in v) {
      if (e is! Map) continue;
      final u = e['url'] is String ? Uri.tryParse(e['url'] as String) : null;
      if (u == null || (u.scheme != 'https' && u.scheme != 'http') || u.host.isEmpty) continue;
      double n(Object? x, double lo, double hi) => x is num && x.isFinite ? x.toDouble().clamp(lo, hi) : 0;
      out.add(AvatarDecoration(id: e['id']?.toString(), url: u, angle: n(e['angle'], -0.5, 0.5), flipH: e['flipH'] == true, offsetX: n(e['offsetX'], -0.25, 0.25), offsetY: n(e['offsetY'], -0.25, 0.25)));
      if (out.length >= 8) break;
    }
    return out;
  }
}

/// 選べるアイコンフレーム 1 つ (D-892、Misskey の `get-avatar-decorations`)。[roleIds] が空でなければ、そのロールの人だけ。
@immutable
class AvatarDecorationOption {
  const AvatarDecorationOption({required this.id, required this.name, required this.url, this.description = '', this.roleIds = const []});
  final String id;
  final String name;
  final String description;
  final Uri url;
  final List<String> roleIds;
}
