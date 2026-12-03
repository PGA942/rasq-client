import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart'
    show pluginRegistryProvider, usableSessionsProvider;
import '../../backend/rasq_account_page_api.dart';
import '../../backend/server_info_api.dart';

RasqServerInfo? watchSnsTileServer(WidgetRef ref, RasqSnsTile tile) =>
    ref.watch(serverInfoProvider(tile.instance.toLowerCase())).value;

String snsTileServerName(RasqSnsTile tile, RasqServerInfo? server) {
  final name = tile.serverName;
  return name != null && name.trim().isNotEmpty
      ? name
      : server?.displayName ?? tile.instance;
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
