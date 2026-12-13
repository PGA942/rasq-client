import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_models/rasq_models.dart';

import '../../backend/announcements_api.dart';
import '../../session/session_providers.dart';
import '../child_safe/child_safe_providers.dart' show childGateProvider;
import '../settings/settings_dsl.dart';

/// お知らせの既読(端末の KV `announcements.v1` の `read`)。RASQ のお知らせの既読はサーバーへ送らない。
const announcementsArea = 'announcements';

final announcementReadProvider = Provider<Set<String>>((ref) {
  final raw = ref.watch(settingsAreaProvider(announcementsArea)).value?['read'];
  return raw is List ? {for (final e in raw) '$e'} : const {};
});

/// 覚えておく既読の数。
const _readLimit = 300;

Future<void> _remember(WidgetRef ref, String key) async {
  final store = ref.read(settingsAreaProvider(announcementsArea).notifier);
  final now = (await ref.read(settingsAreaProvider(announcementsArea).future))['read'];
  final all = [if (now is List) for (final e in now) if ('$e' != key) '$e', key];
  await store.set('read', all.length > _readLimit ? all.sublist(all.length - _readLimit) : all);
}

Future<void> markRasqAnnouncementRead(WidgetRef ref, RasqAnnouncement a) => _remember(ref, 'rasq|${a.id}');

bool isRasqAnnouncementRead(Set<String> read, RasqAnnouncement a) => read.contains('rasq|${a.id}');

/// SNS のサーバーからのお知らせ 1 件 + 受け取ったアカウント (D-657)。
@immutable
class SnsAnnouncementItem {
  const SnsAnnouncementItem({required this.account, required this.announcement});
  final AccountId account;
  final SnsAnnouncement announcement;

  String get key => 'sns|${account.key}|${announcement.id}';
}

/// サーバーのお知らせを読める SNS のアカウントがあるか (D-915: 通知の「運営」タブを出す)。
final snsAnnouncementsSupportedProvider = Provider<bool>((ref) {
  final accounts = ref.watch(sessionsProvider).value?.sessions ?? const [];
  return accounts.any((a) => ref.watch(sessionForAccountProvider(a.account.key))?.supportsAnnouncements ?? false);
});

/// つないでいるアカウント全部のお知らせ(新しい順)。同じサーバーの同じお知らせは 1 つに。読めないアカウントは飛ばす。
final snsAnnouncementsProvider = FutureProvider.autoDispose<List<SnsAnnouncementItem>>((ref) async {
  final accounts = (await ref.watch(sessionsProvider.future)).sessions;
  final gate = ref.watch(childGateProvider);
  final lists = await Future.wait([
    for (final a in accounts)
      () async {
        final s = ref.read(sessionForAccountProvider(a.account.key));
        if (s == null || !s.supportsAnnouncements) return const <SnsAnnouncementItem>[];
        try {
          final list = await s.announcements().timeout(const Duration(seconds: 15));
          return [
            for (final x in list)
              if (!gate.textHidden('${x.title}\n${x.text}')) SnsAnnouncementItem(account: a.account, announcement: x),
          ];
        } catch (e) {
          debugPrint('sns announcements: $e');
          return const <SnsAnnouncementItem>[];
        }
      }(),
  ]);
  final seen = <String>{};
  final all = [
    for (final l in lists)
      for (final x in l)
        if (seen.add('${x.account.kind.name}|${x.account.instance}|${x.announcement.id}')) x,
  ];
  final epoch = DateTime.fromMillisecondsSinceEpoch(0);
  return all..sort((a, b) => (b.announcement.createdAt ?? epoch).compareTo(a.announcement.createdAt ?? epoch));
});

bool isSnsAnnouncementRead(Set<String> read, SnsAnnouncementItem x) => x.announcement.read || read.contains(x.key);

/// 既読にする: SNS へ書いてから、端末にも。SNS へ書けなければ false(未読のまま)。
Future<bool> markSnsAnnouncementRead(WidgetRef ref, SnsAnnouncementItem x) async {
  final s = ref.read(sessionForAccountProvider(x.account.key));
  if (s == null) return false;
  try {
    await s.markAnnouncementRead(x.announcement.id);
  } catch (e) {
    debugPrint('sns announcement read: $e');
    return false;
  }
  await _remember(ref, x.key);
  return true;
}
