import 'package:rasq_models/rasq_models.dart';

import '../features/vc/astell_post_share.dart' show parseSnsPostUrl, postWebUrl;

/// 文字だけの共有のリンク (D-646): `<Central>/app/open#…`(RASQ の Web クライアント)/ `rasq://open#…`(アプリ)。
///
/// どの投稿かは `#` の後ろに置く(ブラウザーは `#` の後ろをサーバーへ送らない = 誰がどの投稿を開いたかを Central に残さない。
/// オートリダイレクトの拡張と同じ考え)。中身は URL ではなく部品だけを持ち、行き先は受けた側が組む
/// (よその好きな URL へ飛ばすリンクにしない)。
///
/// - 投稿: `p/misskey/<host>/<id>`、`p/mastodon/<host>/<id>/<作者>`、`p/bluesky/bsky.app/<did かハンドル>/<rkey>`
/// - ユーザー: `u/<misskey|mastodon>/<host>/<名前>`、`u/bluesky/bsky.app/<did かハンドル>`
const openLinkHost = 'open';
const openLinkWebPath = '/app/open';

/// Web クライアントの専用ホスト (D-871 / rasq-central S-152、`--dart-define=RASQ_WEB_APP_URL=https://apps.rasq.io`)。
/// あれば共有のリンクを `{これ}/open#…` で作る(Central の `/app/open` も転送で届くが、アドレスに api. が出る)。
/// 空なら今までどおり `<Central>/app/open#…`。
const webAppUrlDefine = String.fromEnvironment('RASQ_WEB_APP_URL');

/// 専用ホストの Web クライアントの中の共有のリンクの場所(ルートから配るので `/app` が付かない)。
const openLinkWebAppPath = '/open';

/// [raw] を Web クライアントの起点(scheme・ホスト・ポートだけ)に。使えなければ null。
Uri? webAppOrigin(String raw) {
  final u = raw.isEmpty ? null : Uri.tryParse(raw.trim());
  if (u == null || !(u.scheme == 'https' || u.scheme == 'http') || u.host.isEmpty) return null;
  return Uri(scheme: u.scheme, host: u.host, port: u.hasPort ? u.port : null);
}

bool _sameOrigin(Uri a, Uri b) => a.scheme == b.scheme && a.host.toLowerCase() == b.host.toLowerCase() && a.port == b.port;
const _blueskyHost = 'bsky.app';

final _host = RegExp(r'^(?=.{4,253}$)(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+(?:[a-z]{2,63}|xn--[a-z0-9-]{2,59})$');
final _misskeyId = RegExp(r'^[A-Za-z0-9]{1,64}$');
final _mastodonId = RegExp(r'^[0-9]{1,32}$');
final _name = RegExp(r'^[A-Za-z0-9_](?:[A-Za-z0-9_.-]{0,126})(?:@[A-Za-z0-9.-]{1,253})?$');
final _actor = RegExp(r'^(?:did:(?:plc:[a-z0-9]{1,64}|web:[a-z0-9.-]{1,253})|[A-Za-z0-9][A-Za-z0-9.-]{0,252})$');
final _rkey = RegExp(r'^[A-Za-z0-9_~-]{1,64}$');

class RasqOpenTarget {
  const RasqOpenTarget._(this.kind, this.host, {this.id, this.name});

  final SnsKind kind;

  /// 投稿 / 人のいるサーバー(Bluesky は `bsky.app`)。
  final String host;

  /// 投稿の id(Bluesky は rkey)。null = ユーザー。
  final String? id;

  /// 名前(Bluesky は did かハンドル)。Misskey の投稿には無い。
  final String? name;

  bool get isPost => id != null;

  /// 形の合わないものは null。
  static RasqOpenTarget? parse(String fragment) {
    if (fragment.length > 800) return null;
    final s = fragment.split('/');
    if (s.length < 4 || s.length > 5 || (s[0] != 'p' && s[0] != 'u')) return null;
    final post = s[0] == 'p';
    final host = s[2];
    if (!_host.hasMatch(host)) return null;
    switch (s[1]) {
      case 'misskey' || 'mastodon' when !post && s.length == 4 && _name.hasMatch(s[3]):
        return RasqOpenTarget._(SnsKind.values.byName(s[1]), host, name: s[3]);
      case 'misskey' when post && s.length == 4 && _misskeyId.hasMatch(s[3]):
        return RasqOpenTarget._(SnsKind.misskey, host, id: s[3]);
      case 'mastodon' when post && s.length == 5 && _mastodonId.hasMatch(s[3]) && _name.hasMatch(s[4]):
        return RasqOpenTarget._(SnsKind.mastodon, host, id: s[3], name: s[4]);
      case 'bluesky' when host == _blueskyHost && _actor.hasMatch(s[3]):
        if (!post && s.length == 4) return RasqOpenTarget._(SnsKind.bluesky, host, name: s[3]);
        if (post && s.length == 5 && _rkey.hasMatch(s[4])) return RasqOpenTarget._(SnsKind.bluesky, host, id: s[4], name: s[3]);
    }
    return null;
  }

  /// リンクに出来ない投稿(mixi2 など・形の分からない id)は null。
  static RasqOpenTarget? ofPost(Post p) {
    final at = RegExp(r'^at://([^/]+)/app\.bsky\.feed\.post/([^/]+)$');
    if (p.account.kind == SnsKind.bluesky) {
      final m = at.firstMatch(p.id);
      return m == null ? null : parse('p/bluesky/$_blueskyHost/${m.group(1)}/${m.group(2)}');
    }
    // 投稿の URL があれば元のサーバーのもの(連合の写しの id は、そのサーバーでしか通じない)。
    final url = p.url;
    if (url != null && url.port == 443) {
      final origin = parseSnsPostUrl('$url');
      if (origin != null && url.isScheme('https')) {
        final host = origin.instance.toLowerCase();
        if (origin.sns == 'misskey') return parse('p/misskey/$host/${origin.id}');
        if (origin.sns == 'mastodon') {
          final segs = url.pathSegments.where((s) => s.isNotEmpty).toList();
          final name = segs.first.startsWith('@') ? segs.first.substring(1) : segs[1];
          return parse('p/mastodon/$host/${origin.id}/$name');
        }
      }
    }
    final host = p.account.instance.toLowerCase();
    return switch (p.account.kind) {
      SnsKind.misskey => parse('p/misskey/$host/${p.id}'),
      SnsKind.mastodon => parse('p/mastodon/$host/${p.id}/${_acctOn(p.author.account, host)}'),
      _ => null,
    };
  }

  static RasqOpenTarget? ofUser(UserSummary u) => switch (u.account.kind) {
        SnsKind.bluesky => parse('u/bluesky/$_blueskyHost/${u.id.startsWith('did:') ? u.id : u.account.handle}'),
        SnsKind.misskey || SnsKind.mastodon => parse('u/${u.account.kind.name}/${u.account.instance.toLowerCase()}/${u.account.handle.split('@').first}'),
        _ => null,
      };

  static String _acctOn(AccountId author, String host) =>
      author.handle.contains('@') || author.instance.toLowerCase() == host ? author.handle : '${author.handle}@${author.instance.toLowerCase()}';

  String get fragment => [isPost ? 'p' : 'u', kind.name, host, if (kind == SnsKind.bluesky) ...[name!, ?id] else ...[?id, ?name]].join('/');

  /// `SnsSession.post` に渡す id。
  String? get postId => id == null ? null : (kind == SnsKind.bluesky ? 'at://$name/app.bsky.feed.post/$id' : id);

  /// 元のサービスの URL。
  Uri get originalUrl => Uri.parse(switch (kind) {
        SnsKind.bluesky => 'https://$host/profile/$name${isPost ? '/post/$id' : ''}',
        SnsKind.misskey when isPost => 'https://$host/notes/$id',
        _ => 'https://$host/@$name${isPost ? '/$id' : ''}',
      });

  /// Web クライアントのリンク。専用ホスト([webApp]、D-871)があればその `/open`、無ければ [central] のオリジンの `/app/open`
  /// ([central] の起点のパスは捨てる)。
  Uri webUrl(Uri central, {String webApp = webAppUrlDefine}) {
    final web = webAppOrigin(webApp);
    if (web != null) return web.replace(path: openLinkWebAppPath, fragment: fragment);
    return Uri(scheme: central.scheme, host: central.host, port: central.hasPort ? central.port : null, path: openLinkWebPath, fragment: fragment);
  }

  Uri get appUrl => Uri.parse('rasq://$openLinkHost#$fragment');
}

/// [url] がこの Central の Web クライアント(Central の `/app/open`、または専用ホスト [webApp] の `/open`、D-871)の
/// 共有リンクなら、その中身。
RasqOpenTarget? rasqOpenTargetIn(Uri url, Uri? central, {String webApp = webAppUrlDefine}) {
  final web = webAppOrigin(webApp);
  if (web != null && _sameOrigin(url, web) && url.path == openLinkWebAppPath) return RasqOpenTarget.parse(url.fragment);
  if (central == null || !_sameOrigin(url, central)) return null;
  return url.path == openLinkWebPath ? RasqOpenTarget.parse(url.fragment) : null;
}

/// 紹介ページ / RASQ Lite のホスト (D-933、Central の `CENTRAL_SITE_URL`、S-152 / S-156。`--dart-define=RASQ_SITE_URL=https://rasq.io`)。
/// そこの `/p/<id>` は RASQ Lite(Web クライアント)の投稿のページ。
const siteUrlDefine = String.fromEnvironment('RASQ_SITE_URL');

/// RASQ Lite のオリジン: [site](指定があれば)、無ければ [central] のホストが `api.` で始まるならそれを外したもの(api.rasq.io → rasq.io)、
/// それも無ければ [central] のオリジン(手元の開発では Central が Lite も配る)。
Uri liteOrigin(Uri central, {String site = siteUrlDefine}) {
  final s = webAppOrigin(site);
  if (s != null) return s;
  final host = central.host.toLowerCase();
  final bare = host.startsWith('api.') && host.split('.').length > 2 ? host.substring(4) : host;
  return Uri(scheme: central.scheme, host: bare, port: central.hasPort ? central.port : null);
}

/// RASQ の投稿の Web クライアントのリンク (D-933): `<Lite>/p/<id>`(前は Central の `/p/<id>` = 古い HTML のページ)。
Uri rasqPostWebLink(Uri central, String id, {String site = siteUrlDefine}) => liteOrigin(central, site: site).replace(path: '/p/$id');

/// 共有するときの投稿のリンク (D-933、ユーザー指定 2026-12-14「投稿共有は web クライアントのリンクに」):
/// RASQ の投稿は Lite の `/p/<id>`、SNS の投稿は Web クライアントの `/open#…`(D-646)。どちらも作れなければ元の SNS の URL。
Uri postShareLink(Post post, {required Uri? central, required bool rasq, String webApp = webAppUrlDefine, String site = siteUrlDefine}) {
  if (central != null) {
    if (rasq) return rasqPostWebLink(central, post.id, site: site);
    if (RasqOpenTarget.ofPost(post) case final t?) return t.webUrl(central, webApp: webApp);
  }
  return postWebUrl(post);
}
