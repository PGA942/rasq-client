import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/notifications/misskey_achievements.dart';
import 'package:rasq_client/features/notifications/misskey_achievements_screen.dart';
import 'package:rasq_client/l10n/l10n.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

const account = AccountId(
  kind: SnsKind.misskey,
  instance: 'social.example:8443',
  handle: 'reader',
);
const author = UserSummary(id: 'user', account: account, displayName: 'Reader');
Post note(String body, DateTime at, {Post? quote}) => Post(
  id: 'note',
  account: account,
  author: author,
  createdAt: at,
  body: body,
  quote: quote,
);

class _Session implements AchievementSession {
  final claims = <String>[];
  bool failNext = false;

  @override
  Future<AccountAchievements> achievements() async => const AccountAchievements(
    [SnsAchievement('notes1', null)],
    notesCount: 10,
  );

  @override
  Future<void> claimAchievement(String id) async {
    if (failNext) {
      failNext = false;
      throw StateError('no grant');
    }
    claims.add(id);
  }
}

void main() {
  test(
    'published notes use server count, local publication time, author and body',
    () {
      final at = DateTime(2026, 11, 26, 3);
      final post = note('I ❤ Misskey', at, quote: note('first', at));
      expect(publishedAchievementIds(post, 10), [
        'notes10',
        'iLoveMisskey',
        'selfQuote',
        'postedAtLateNight',
        'postedAt0min0sec',
      ]);
      expect(
        publishedAchievementIds(
          note('ordinary', DateTime(2026, 11, 26, 4, 0, 1)),
          11,
        ),
        isEmpty,
      );
    },
  );

  test(
    'parallel events skip existing grants, failed claims remain retryable',
    () async {
      final session = _Session();
      final tracker = MisskeyAchievementTracker(session, () {});
      await Future.wait([
        for (var i = 0; i < 2; i++)
          tracker.record((_) => ['notes1', 'notes10']),
      ]);
      expect(session.claims, ['notes10']);
      session.failNext = true;
      await expectLater(
        tracker.record((_) => ['viewAchievements3min']),
        throwsStateError,
      );
      await tracker.record((_) => ['viewAchievements3min']);
      expect(session.claims.last, 'viewAchievements3min');
    },
  );

  test(
    'web actions use the receiving account and reject unrelated hosts or kinds',
    () {
      expect(
        misskeyWebDestination(account, 'login').toString(),
        'https://social.example:8443/settings/security',
      );
      expect(
        misskeyWebDestination(account, 'createToken')?.path,
        '/settings/apps',
      );
      expect(
        misskeyWebDestination(account, 'https://elsewhere.example'),
        isNull,
      );
      for (final host in [
        'user@other.example',
        'server.example/path',
        'server.example?query',
      ]) {
        expect(
          misskeyWebDestination(
            AccountId(kind: SnsKind.misskey, instance: host, handle: 'x'),
            'login',
          ),
          isNull,
        );
      }
      final notice = SnsWire.notificationFrom({
        'kind': 'system',
        'systemType': 'achievementEarned',
        'achievementId': 'notes10',
      }, account: account);
      expect(notice.isAchievement, isTrue);
      expect(notice.achievementId, 'notes10');
      expect(
        SnsWire.notificationFrom({
          'kind': 'system',
          'systemType': 'login',
        }, account: account).isAchievement,
        isFalse,
      );
    },
  );

  test('ordered dates, unknown fork awards, malformed timestamps and translated labels', () {
    final s = AccountAchievements.fromWire({
      'items': [
        {'name': 'fork100', 'unlockedAt': 'invalid'},
        {'name': 'notes1', 'unlockedAt': 0},
        {'name': 'notes10', 'unlockedAt': 1730000000000},
        {'name': false},
      ],
    });
    expect(s.items.map((i) => i.id), ['notes10', 'notes1', 'fork100']);
    expect(s.items.last.unlockedAt, isNull);
    final ja = appL10nFor(const Locale('ja'));
    expect(achievementLabel(ja, 'notes10'), 'ノートを10件投稿');
    expect(achievementLabel(ja, 'fork100'), 'fork100');
    expect(achievementLabel(ja, 'viewAchievements3min'), contains('3分'));
  });
}
