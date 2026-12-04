import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;
import 'package:http/http.dart' as http;

/// 公開ページの見出し(OGP とサイトのアイコン)、D-789。
///
/// アカウントを持っていないサーバーの人のアイコン・サーバーのアイコン、Pixiv のユーザーページのような「OGP からアイコンと
/// 名前が取れる URL」を、アイコンの長押しのプレビュー(`account_preview_fow.dart`)に出すために読む。
/// 読むのは `<head>` だけ(256K 文字まで)。資格情報は付けない(Cookie も無い素の http)。
@immutable
class PublicPageMeta {
  const PublicPageMeta({required this.page, this.title, this.siteName, this.image, this.icon});

  /// 読んだページ(リダイレクトの後)。
  final Uri page;

  /// `og:title`(無ければ `twitter:title`)。
  final String? title;

  /// `og:site_name`。
  final String? siteName;

  /// `og:image`(無ければ `twitter:image`)。
  final Uri? image;

  /// サイトのアイコン(`apple-touch-icon` の大きいもの → `icon`)。
  final Uri? icon;
}

/// 読みに行ってよい URL か: https、ポート・ユーザー情報なし、ドメイン名(IP の直書き・localhost・.local は読まない)。
bool isPublicWebUrl(Uri? url) {
  if (url == null || !url.isScheme('https') || url.userInfo.isNotEmpty || url.hasPort) return false;
  final host = url.host.toLowerCase();
  if (!host.contains('.') || host.endsWith('.local') || host.endsWith('.localhost') || host == 'localhost') return false;
  if (RegExp(r'^[\d.]+$').hasMatch(host) || host.contains(':')) return false;
  return true;
}

/// 画像の URL として使ってよいか(https、ユーザー情報・ポートなし)。
Uri? _image(String? raw, Uri base) {
  if (raw == null || raw.trim().isEmpty) return null;
  final u = Uri.tryParse(raw.trim());
  if (u == null) return null;
  final abs = base.resolveUri(u);
  return abs.isScheme('https') && abs.userInfo.isEmpty && !abs.hasPort ? abs : null;
}

/// テストで差し替える(既定は素の [http.Client])。
final publicMetaHttpClientProvider = Provider<http.Client Function()>((ref) => http.Client.new);

/// [url] の公開ページの見出し。読めなければ null。同じ URL は覚えておく(プレビューを開き直しても読み直さない)。
final publicPageMetaProvider = FutureProvider.family<PublicPageMeta?, Uri>((ref, url) async {
  if (!isPublicWebUrl(url)) return null;
  final client = ref.watch(publicMetaHttpClientProvider)();
  try {
    return await fetchPublicPageMeta(client, url).timeout(const Duration(seconds: 6));
  } catch (e) {
    debugPrint('page meta $url: $e');
    return null;
  } finally {
    client.close();
  }
});

/// [url] の `<head>` を読んで見出しを取る。リダイレクトは 3 回まで(行き先も [isPublicWebUrl] で確かめる)。
Future<PublicPageMeta?> fetchPublicPageMeta(http.Client client, Uri url) async {
  var target = url;
  for (var hop = 0; hop < 4; hop++) {
    if (!isPublicWebUrl(target)) return null;
    final request = http.Request('GET', target)
      ..followRedirects = false
      // 一部のサイト(X など)はブラウザ以外に OGP を返さない。
      ..headers['User-Agent'] = 'Mozilla/5.0 (compatible; RASQ link preview)'
      ..headers['Accept'] = 'text/html';
    final response = await client.send(request).timeout(const Duration(seconds: 4));
    if (response.isRedirect || (response.statusCode >= 300 && response.statusCode < 400)) {
      final location = response.headers['location'];
      await response.stream.drain<void>().catchError((_) {});
      if (location == null) return null;
      target = target.resolve(location);
      continue;
    }
    if (response.statusCode != 200) {
      await response.stream.drain<void>().catchError((_) {});
      return null;
    }
    final head = await _readHead(response.stream);
    return parsePublicPageMeta(head, target);
  }
  return null;
}

Future<String> _readHead(Stream<List<int>> stream) async {
  const maxHeadCharacters = 256 * 1024;
  final headEnd = RegExp(r'</head\s*>', caseSensitive: false);
  var head = '';
  await for (final chunk in stream.transform(const Utf8Decoder(allowMalformed: true))) {
    final remaining = maxHeadCharacters - head.length;
    head += chunk.length <= remaining ? chunk : chunk.substring(0, remaining);
    final end = headEnd.firstMatch(head);
    if (end != null) return head.substring(0, end.end);
    if (head.length >= maxHeadCharacters) break;
  }
  return head;
}

/// `<head>` の文字列 → 見出し(テスト用に公開)。
PublicPageMeta parsePublicPageMeta(String head, Uri page) {
  final doc = html.parse(head).head;
  String? meta(String key) {
    for (final m in doc?.querySelectorAll('meta') ?? const <dom.Element>[]) {
      final k = m.attributes['property'] ?? m.attributes['name'];
      if (k?.toLowerCase() == key) {
        final v = m.attributes['content']?.trim();
        if (v != null && v.isNotEmpty) return v;
      }
    }
    return null;
  }

  Uri? icon;
  var best = -1;
  for (final l in doc?.querySelectorAll('link') ?? const <dom.Element>[]) {
    final rel = (l.attributes['rel'] ?? '').toLowerCase().split(RegExp(r'\s+'));
    final apple = rel.contains('apple-touch-icon') || rel.contains('apple-touch-icon-precomposed');
    if (!apple && !rel.contains('icon')) continue;
    final href = _image(l.attributes['href'], page);
    if (href == null || href.path.toLowerCase().endsWith('.svg')) continue;
    final size = int.tryParse(RegExp(r'(\d+)x\d+').firstMatch(l.attributes['sizes'] ?? '')?.group(1) ?? '') ?? (apple ? 180 : 32);
    // アップルのアイコン(正方形で大きい)を先に。
    final score = (apple ? 10000 : 0) + size;
    if (score > best) {
      best = score;
      icon = href;
    }
  }
  String? clean(String? s) => s == null ? null : (html.parseFragment(s).text ?? s).trim();
  return PublicPageMeta(
    page: page,
    title: clean(meta('og:title') ?? meta('twitter:title')),
    siteName: clean(meta('og:site_name')),
    image: _image(meta('og:image') ?? meta('og:image:url') ?? meta('twitter:image'), page),
    icon: icon,
  );
}

/// Bluesky の公開 API でプロフィール(アイコンと名前)。bsky.app のページの `og:image` はバナーなので使わない。
final blueskyPublicProfileProvider = FutureProvider.family<({Uri? avatar, String? displayName})?, String>((ref, actor) async {
  final client = ref.watch(publicMetaHttpClientProvider)();
  try {
    final url = Uri.https('public.api.bsky.app', '/xrpc/app.bsky.actor.getProfile', {'actor': actor});
    final r = await client.get(url, headers: {'Accept': 'application/json'}).timeout(const Duration(seconds: 4));
    if (r.statusCode != 200) return null;
    final j = jsonDecode(utf8.decode(r.bodyBytes));
    if (j is! Map) return null;
    final avatar = _image(j['avatar'] as String?, url);
    final name = (j['displayName'] as String?)?.trim();
    return (avatar: avatar, displayName: name == null || name.isEmpty ? null : name);
  } catch (e) {
    debugPrint('bluesky profile $actor: $e');
    return null;
  } finally {
    client.close();
  }
});
