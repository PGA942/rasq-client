import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:html/parser.dart' as html;
import 'package:http/http.dart' as http;

import '../../app/providers.dart'
    show pluginRegistryProvider, usableSessionsProvider;
import '../../backend/rasq_account_page_api.dart';
import '../../backend/server_info_api.dart';
import 'public_page_meta.dart';

RasqServerInfo? watchSnsTileServer(WidgetRef ref, RasqSnsTile tile) =>
    externalSnsAccount(tile.profileUrl) != null
    ? null
    : ref.watch(serverInfoProvider(tile.instance.toLowerCase())).value;

String? snsTileServiceName(RasqSnsTile tile) =>
    switch (externalSnsAccount(tile.profileUrl)?.kind) {
      'youtube' => 'YouTube',
      'reddit' => 'Reddit',
      _ => null,
    };

Widget? snsTileServiceIcon(RasqSnsTile tile) =>
    switch (snsTileServiceName(tile)) {
      'YouTube' => const Icon(
        Icons.smart_display,
        size: 16,
        color: Color(0xFFE60000),
      ),
      'Reddit' => const Icon(Icons.reddit, size: 16, color: Color(0xFFE84300)),
      _ => null,
    };

String snsTileServerName(RasqSnsTile tile, RasqServerInfo? server) {
  final name = tile.serverName;
  return name != null && name.trim().isNotEmpty
      ? name
      : snsTileServiceName(tile) ?? server?.displayName ?? tile.instance;
}

Uri? watchSnsTileAvatar(WidgetRef ref, RasqSnsTile tile) {
  if (tile.avatarUrl != null) return tile.avatarUrl;
  final external = externalSnsAccount(tile.profileUrl);
  if (external != null) {
    return ref.watch(externalProfileAvatarProvider(external.profileUrl!)).value;
  }
  final viaAccount = ref
      .watch(
        snsTileAvatarProvider((
          kind: tile.kind,
          host: tile.instance,
          handle: tile.handle,
        )),
      )
      .value;
  return viaAccount ?? watchPublicSnsAvatar(ref, tile);
}

/// アカウントを持っていない SNS / サーバーの人のアイコン (D-789): 自分のアカウントで引けなければ、公開の情報から。
/// Bluesky は公開 API(bsky.app のページの `og:image` はバナー)、ほかはプロフィールのページの `og:image`
/// (Misskey / Mastodon / X はアイコン)。
Uri? watchPublicSnsAvatar(WidgetRef ref, RasqSnsTile tile) {
  if (tile.kind == 'bluesky') {
    return ref.watch(blueskyPublicProfileProvider(tile.handle)).value?.avatar;
  }
  final page = tile.profileUrl;
  if (!isPublicWebUrl(page)) return null;
  return ref.watch(publicPageMetaProvider(page!)).value?.image;
}

/// タイルのサーバー(サービス)の印 (D-789): アイコンと名前。アイコンは タイルの値 → Central のサーバー情報 →
/// プロフィールのページのアイコン → サーバーのトップページのアイコン の順(アカウントの無いサーバーでも出るように)。
/// 名前は [snsTileServerName](読めなければページの `og:site_name`)。
({Uri? icon, String name}) watchSnsTileBadge(WidgetRef ref, RasqSnsTile tile) {
  final server = tile.serverIconUrl == null || (tile.serverName?.trim().isEmpty ?? true) ? watchSnsTileServer(ref, tile) : null;
  var icon = tile.serverIconUrl ?? server?.iconUrl;
  String? siteName;
  if (icon == null && snsTileServiceIcon(tile) == null) {
    final page = tile.profileUrl;
    final profileMeta = isPublicWebUrl(page) ? ref.watch(publicPageMetaProvider(page!)).value : null;
    icon = profileMeta?.icon;
    siteName = profileMeta?.siteName;
    if (icon == null) {
      final home = watchServerHomeMeta(ref, tile.instance);
      icon = home?.icon;
      siteName ??= home?.siteName;
    }
  }
  final named = tile.serverName != null && tile.serverName!.trim().isNotEmpty;
  final name = !named && server == null && siteName != null ? siteName : snsTileServerName(tile, server);
  return (icon: icon, name: name);
}

/// サーバーのトップページの見出し(アイコンと `og:site_name`)。Central にサーバー情報が無いとき用 (D-789)。
PublicPageMeta? watchServerHomeMeta(WidgetRef ref, String host) {
  final home = Uri.tryParse('https://${host.toLowerCase()}/');
  return isPublicWebUrl(home) ? ref.watch(publicPageMetaProvider(home!)).value : null;
}

final externalProfileAvatarProvider = FutureProvider.autoDispose
    .family<Uri?, Uri>((ref, url) async {
      final profile = externalSnsAccount(url);
      if (profile == null) return null;
      final client = http.Client();
      try {
        return await fetchExternalProfileAvatar(
          client,
          profile,
        ).timeout(const Duration(seconds: 4));
      } catch (_) {
        return null;
      } finally {
        client.close();
      }
    });

/// Only read public profile metadata. No credentials are attached to this request.
Future<Uri?> fetchExternalProfileAvatar(
  http.Client client,
  RasqSnsTile profile,
) async {
  final canonical = externalSnsAccount(profile.profileUrl);
  if (canonical == null) return null;
  final request = http.Request('GET', canonical.profileUrl!)
    ..followRedirects = false;
  final response = await client
      .send(request)
      .timeout(const Duration(seconds: 4));
  if (response.statusCode != 200) return null;

  const maxHeadCharacters = 256 * 1024;
  final headEnd = RegExp(r'</head\s*>', caseSensitive: false);
  var head = '';
  await for (final chunk in response.stream.transform(
    const Utf8Decoder(allowMalformed: true),
  )) {
    final remaining = maxHeadCharacters - head.length;
    head += chunk.length <= remaining ? chunk : chunk.substring(0, remaining);
    final end = headEnd.firstMatch(head);
    if (end != null) {
      head = head.substring(0, end.end);
      break;
    }
    if (head.length == maxHeadCharacters) break;
  }
  final images = html
      .parse(head)
      .head
      ?.querySelectorAll('meta[property="og:image"]');
  if (images == null) return null;
  for (final meta in images) {
    final url = Uri.tryParse(meta.attributes['content'] ?? '');
    if (url == null ||
        !url.isScheme('https') ||
        url.userInfo.isNotEmpty ||
        url.hasPort) {
      continue;
    }
    final allowed = switch (canonical.kind) {
      'youtube' =>
        url.host == 'yt3.googleusercontent.com' || url.host == 'yt3.ggpht.com',
      'reddit' => const {
        'i.redd.it',
        'preview.redd.it',
        'external-preview.redd.it',
        'styles.redditmedia.com',
        'www.redditstatic.com',
      }.contains(url.host),
      _ => false,
    };
    if (allowed) return url;
  }
  return null;
}

final snsTileAvatarProvider = FutureProvider.autoDispose
    .family<Uri?, ({String kind, String host, String handle})>((
      ref,
      target,
    ) async {
      final registry = ref.watch(pluginRegistryProvider);
      const federated = {'misskey', 'mastodon', 'fediverse'};
      final sessions =
          ref.watch(usableSessionsProvider).where((session) {
            final kind = session.account.kind.name;
            return kind == target.kind ||
                (federated.contains(target.kind) && federated.contains(kind));
          }).toList()..sort((a, b) {
            int rank(String host) =>
                host.toLowerCase() == target.host.toLowerCase() ? 0 : 1;
            return rank(a.account.instance).compareTo(rank(b.account.instance));
          });
      for (final account in sessions.take(3)) {
        if (registry.plugin(account.pluginId) == null) continue;
        final sameHost =
            account.account.instance.toLowerCase() == target.host.toLowerCase();
        try {
          final profile = await registry
              .session(account)
              .userByHandle(target.handle, host: sameHost ? null : target.host)
              .timeout(const Duration(seconds: 3));
          final avatar = profile?.summary.avatarUrl;
          if (avatar != null &&
              (avatar.isScheme('http') || avatar.isScheme('https'))) {
            return avatar;
          }
        } catch (_) {
          // 他の対応アカウントで取得できる場合がある。
        }
      }
      return null;
    });
