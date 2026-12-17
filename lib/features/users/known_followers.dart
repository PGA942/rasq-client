import 'package:flutter/material.dart' hide Page;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';

import '../../backend/rasq_account_page_api.dart' show rasqAccountPageApiProvider, rasqFollowingProvider;
import '../../l10n/l10n.dart';
import '../../session/session_providers.dart' show sessionForAccountProvider;

/// 「{A}さんと{B}さん、他 N 人以上にフォローされています」(D-950、ユーザー指定 2026-12-17、ユーザーページのフォロー中の下)。
///
/// まず SNS に聞く (D-956、ユーザー指定 2026-12-17): Mastodon = `familiar_followers`、Bluesky = `getKnownFollowers`
/// ([SnsSession.knownFollowers])。口の無い SNS (Misskey など) だけ、**自分のフォロー**(アカウントごとに 1 度、[knownFollowersMyLimit] 人まで)と **その人のフォロワーの先頭**
/// ([knownFollowersTheirLimit] 人まで)の重なりを数える。全部は見ていないので「以上」。
const knownFollowersMyLimit = 1000;
const knownFollowersTheirLimit = 400;

/// 顔と名前(SNS の人 / RASQ アカウント)。
typedef KnownFollower = ({String name, Uri? avatarUrl});
typedef KnownFollowers = ({List<KnownFollower> users, int total});

KnownFollower _ofSummary(UserSummary u) => (name: u.displayName.trim().isEmpty ? u.handle : u.displayName.trim(), avatarUrl: u.avatarUrl);

Future<List<UserSummary>> _pages(Future<Page<UserSummary>> Function(String? cursor) next, int limit) async {
  final out = <UserSummary>[];
  String? cursor;
  do {
    final page = await next(cursor);
    out.addAll(page.items);
    cursor = page.items.isEmpty ? null : page.nextCursor;
  } while (cursor != null && out.length < limit);
  return out;
}

/// 自分がフォローしている人の id(アカウントごと)。取れなければ空。
final myFollowingIdsProvider = FutureProvider.family<Set<String>, String?>((ref, account) async {
  final s = ref.watch(sessionForAccountProvider(account));
  if (s == null) return const {};
  try {
    final me = await s.me();
    final list = await _pages((c) => s.following(me.id, cursor: c, limit: 80), knownFollowersMyLimit);
    return {for (final u in list) u.id};
  } catch (_) {
    return const {};
  }
});

/// [userId] をフォローしている人のうち、自分がフォローしている人(先に見つかった順)と、その数。
final knownFollowersProvider = FutureProvider.autoDispose.family<KnownFollowers, ({String userId, String? account})>((ref, k) async {
  const none = (users: <KnownFollower>[], total: 0);
  final s = ref.watch(sessionForAccountProvider(k.account));
  if (s == null) return none;
  try {
    final r = await s.knownFollowers(k.userId, limit: 20);
    return (users: [for (final u in r.users) _ofSummary(u)], total: r.total ?? r.users.length);
  } on UnsupportedError {
    // 下で数える。
  } catch (_) {
    return none;
  }
  final mine = await ref.watch(myFollowingIdsProvider(k.account).future);
  if (mine.isEmpty) return none;
  try {
    final theirs = await _pages((c) => s.followers(k.userId, cursor: c, limit: 80), knownFollowersTheirLimit);
    final known = [for (final u in theirs) if (mine.contains(u.id)) _ofSummary(u)];
    return (users: known, total: known.length);
  } catch (_) {
    return none;
  }
});

/// RASQ アカウントのページの同じ行 (D-950): 自分(RASQ アカウント)のフォローと、その人のフォロワー(先頭)の重なり。
final rasqKnownFollowersProvider = FutureProvider.autoDispose.family<KnownFollowers, String>((ref, handle) async {
  const none = (users: <KnownFollower>[], total: 0);
  final mine = await ref.watch(rasqFollowingProvider.future);
  final api = ref.watch(rasqAccountPageApiProvider);
  if (mine.isEmpty || api == null) return none;
  try {
    final known = <KnownFollower>[];
    var seen = 0;
    DateTime? before;
    while (seen < knownFollowersTheirLimit) {
      final page = await api.followList(handle, followers: true, before: before, limit: 100);
      for (final e in page) {
        if (mine.contains(e.id)) known.add((name: e.displayName.trim().isEmpty ? e.handle : e.displayName.trim(), avatarUrl: e.avatarUrl));
      }
      seen += page.length;
      if (page.length < 100 || page.last.createdAt == null) break;
      before = page.last.createdAt;
    }
    return (users: known, total: known.length);
  } catch (_) {
    return none;
  }
});

/// 文面(名前は 2 人まで)。
String knownFollowersText(AppLocalizations l, List<KnownFollower> users, int total) {
  if (users.isEmpty) return '';
  if (total == 1) return l.usersKnownFollowersOne(users[0].name);
  if (total == 2) return l.usersKnownFollowersTwo(users[0].name, users[1].name);
  return l.usersKnownFollowersMany(users[0].name, users[1].name, total - 2);
}

/// ユーザーページの行: 重ねたアイコン(3 人まで)+ 文面。押すとフォロワーの一覧。いなければ何も出さない。
class KnownFollowersLine extends ConsumerWidget {
  const KnownFollowersLine({super.key, required this.userId, this.account, this.onTap});
  final String userId;
  final String? account;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) => KnownFollowersView(known: ref.watch(knownFollowersProvider((userId: userId, account: account))).value, onTap: onTap);
}

/// 行の見た目(SNS のユーザーページと RASQ アカウントのページで同じ)。
class KnownFollowersView extends StatelessWidget {
  const KnownFollowersView({super.key, required this.known, this.onTap});
  final KnownFollowers? known;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final known = this.known;
    if (known == null || known.total == 0) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final faces = known.users.take(3).toList();
    const size = 22.0, step = 14.0;
    return InkWell(
      key: const ValueKey('user.knownFollowers'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.only(bottom: RasqSpacing.sm),
        child: Row(children: [
          SizedBox(
            width: size + step * (faces.length - 1),
            height: size,
            child: Stack(children: [
              for (final (i, u) in faces.indexed)
                Positioned(
                  left: i * step,
                  child: Container(
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: scheme.surface, width: 1.5)),
                    child: RasqAvatar(imageUrl: u.avatarUrl, size: size - 3, fallbackLabel: u.name),
                  ),
                ),
            ]),
          ),
          const SizedBox(width: RasqSpacing.sm),
          Expanded(
            child: Text(
              knownFollowersText(context.l10n, known.users, known.total),
              key: const ValueKey('user.knownFollowers.text'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: RasqTypography.bodySmall.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
        ]),
      ),
    );
  }
}
