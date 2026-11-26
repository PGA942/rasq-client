import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import '../../session/session_providers.dart';
import '../settings/settings_dsl.dart';
import 'notification_prefs.dart';

final showMisskeyAchievementsProvider = Provider<bool>(
  (ref) =>
      ref
          .watch(settingsAreaProvider(notificationPrefsArea))
          .value?['showMisskeyAchievements'] !=
      false,
);

final achievementSessionProvider =
    Provider.family<AchievementSession?, AccountId>((ref, account) {
      if (account.kind != SnsKind.misskey) return null;
      final login = ref
          .watch(usableSessionsProvider)
          .where((s) => s.account == account)
          .firstOrNull;
      if (login == null) return null;
      final session = ref.watch(pluginRegistryProvider).session(login);
      return session is AchievementSession
          ? session as AchievementSession
          : null;
    });

final earnedAchievementsProvider = FutureProvider.autoDispose
    .family<AccountAchievements, AccountId>((ref, account) {
      final session = ref.watch(achievementSessionProvider(account));
      if (session == null) throw UnsupportedError('Misskey achievements');
      return session.achievements();
    });

const _noteMilestones = {
  1,
  10,
  100,
  500,
  1000,
  5000,
  10000,
  20000,
  30000,
  40000,
  50000,
  60000,
  70000,
  80000,
  90000,
  100000,
};

Iterable<String> publishedAchievementIds(Post post, int? notesCount) sync* {
  if (_noteMilestones.contains(notesCount)) yield 'notes$notesCount';
  final text = post.body.toLowerCase();
  if (text.contains('misskey') && (text.contains('love') || text.contains('❤'))) {
    yield 'iLoveMisskey';
  }
  if (post.quote?.author.id == post.author.id) yield 'selfQuote';
  final at = post.createdAt.toLocal();
  if (at.hour < 4) yield 'postedAtLateNight';
  if (at.minute == 0 && at.second == 0) yield 'postedAt0min0sec';
}

/// Serialize claims for an account. The Misskey endpoint updates its list
/// with a read/modify/write, so concurrent claims could discard an unlock.
class MisskeyAchievementTracker {
  MisskeyAchievementTracker(this.session, this.onChange);
  final AchievementSession session;
  final void Function() onChange;
  Future<void> _pending = Future.value();
  final _acknowledged = <String>{};

  void recordOnce(String name) {
    if (!_acknowledged.contains(name)) record((_) => [name]).ignore();
  }

  Future<void> record(
    Iterable<String> Function(AccountAchievements state) eligible,
  ) {
    final result = _pending.then((_) async {
      final state = await session.achievements();
      _acknowledged.addAll(state.items.map((item) => item.id));
      for (final name in eligible(state)) {
        if (_acknowledged.contains(name)) continue;
        await session.claimAchievement(name);
        _acknowledged.add(name);
        onChange();
      }
    });
    _pending = result.catchError((Object _) {});
    return result;
  }
}

final achievementTrackerProvider =
    Provider.family<MisskeyAchievementTracker?, AccountId>((ref, account) {
      if (!ref.watch(showMisskeyAchievementsProvider)) return null;
      final session = ref.watch(achievementSessionProvider(account));
      if (session == null) return null;
      return MisskeyAchievementTracker(session, () {
        if (ref.mounted) ref.invalidate(earnedAchievementsProvider(account));
      });
    });

void recordMisskeyPublication(WidgetRef ref, SnsSession session, Post post) {
  if (session.account.kind != SnsKind.misskey ||
      !ref.read(showMisskeyAchievementsProvider)) {
    return;
  }
  final tracker = ref.read(achievementTrackerProvider(session.account));
  // A grant failure must not turn an already published note into a failed post.
  tracker
      ?.record((state) => publishedAchievementIds(post, state.notesCount))
      .ignore();
}

Uri? misskeyWebDestination(AccountId account, String? type) {
  if (account.kind != SnsKind.misskey) return null;
  final path = switch (type) {
    'achievementEarned' => '/my/achievements',
    'login' => '/settings/security',
    'createToken' => '/settings/apps',
    _ => null,
  };
  if (path == null) return null;
  final base = Uri.tryParse('https://${account.instance}');
  if (base == null ||
      base.host.isEmpty ||
      base.userInfo.isNotEmpty ||
      base.path.isNotEmpty ||
      base.hasQuery ||
      base.hasFragment) {
    return null;
  }
  return base.replace(path: path);
}
