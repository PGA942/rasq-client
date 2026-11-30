import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_models/rasq_models.dart';

import '../session/session_providers.dart';

const _channel = MethodChannel('rasq/safari_redirect');

/// Share only website hosts for the active account's SNS sessions.
final safariRedirectHostsSyncProvider = Provider<void>((ref) {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return;

  List<String>? lastHosts;
  ref.listen(sessionsProvider, (_, next) {
    if (next.isLoading) return;
    final sessions = next.asData?.value.sessions;
    final hosts =
        sessions
            ?.expand((session) => _websiteHosts(session.account))
            .toSet()
            .toList() ??
        <String>[];
    hosts.sort();
    if (listEquals(hosts, lastHosts)) return;
    lastHosts = hosts;
    unawaited(
      _channel.invokeMethod<void>('setHosts', hosts).catchError((Object error) {
        if (identical(lastHosts, hosts)) lastHosts = null;
        debugPrint('Safari redirect host sync failed: $error');
      }),
    );
  }, fireImmediately: true);
});

Iterable<String> _websiteHosts(AccountId account) sync* {
  switch (account.kind) {
    case SnsKind.bluesky:
      yield 'bsky.app';
    case SnsKind.mastodon:
    case SnsKind.misskey:
      final host = account.instance.trim().toLowerCase();
      if (_domain.hasMatch(host)) yield host;
    case SnsKind.mixi2:
    case SnsKind.other:
      break;
  }
}

final _domain = RegExp(
  r'^(?=.{1,253}$)(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$',
);
