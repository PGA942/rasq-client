import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import '../../app/providers.dart';
import '../../text/inline_spans.dart';
import '../child_safe/child_safe_providers.dart' show childGateProvider;
import '../compose/composer_sheet.dart' show rasqLinkPluginId;
import 'user_list.dart';

/// キーの `account` は表示するユーザーが属するアカウント (D-155: ↓ で選んだ
/// アカウントのセッションで以降の画面を展開する)。null = 現在。
typedef UserKey = ({String id, String? account});

final userProfileProvider = FutureProvider.autoDispose.family<UserProfile, UserKey>((ref, k) async {
  final s = ref.watch(sessionForAccountProvider(k.account));
  if (s == null) throw StateError('not logged in');
  final p = await s.user(k.id);
  await ref.read(userListHelperProvider).primeRelationships([k.id], account: k.account);
  // 名前と自己紹介の絵文字 (D-560): 閲覧中のサーバーの絵文字を取りに行く(その人が持ってきた絵文字は p.summary.emojis)。
  ref.read(emojiCacheProvider.notifier).request({...InlineSpans.emojiShortcodes(p.summary.displayName), ...InlineSpans.emojiShortcodes(p.description ?? '')});
  return p;
});

final userPostsProvider = FutureProvider.autoDispose.family<Page<Post>, ({String id, UserPostsFilter filter, String? account})>((ref, k) async {
  final s = ref.watch(sessionForAccountProvider(k.account));
  if (s == null) return Page.empty();
  // チャイルドセーフ (D-407、指摘 #26): プロフィールの投稿一覧にも、ホームと同じ保護者の表示制限を掛ける。
  final gate = ref.watch(childGateProvider);
  final page = await s.userPosts(k.id, filter: k.filter, limit: userPostsPageSize(s));
  return gate.supervised ? Page(items: gate.filterPosts(page.items), nextCursor: page.nextCursor) : page;
});

/// ユーザーのページの投稿の続き (ユーザー指定 2026-11-23「ユーザーページ下方向も無限ロード化」)。最初のページは
/// [userPostsProvider]、ここは 2 ページ目から。[UserPostsMore.load] は下まで来たときに呼ぶ(読んでいる間 / 終わりなら何もしない)。
typedef UserPostsKey = ({String id, UserPostsFilter filter, String? account});

/// プロフィールの投稿の 1 回に読む件数(ユーザー指定 2026-12-17): 連携 SNS は 30 件、RASQ は 20 件。
int userPostsPageSize(SnsSession s) => s.pluginId == rasqLinkPluginId ? 20 : 30;

@immutable
class UserPostsMoreState {
  const UserPostsMoreState({this.items = const [], this.cursor, this.started = false, this.loading = false, this.done = false});
  final List<Post> items;
  final String? cursor;

  /// 最初のページのカーソルから読み始めたか。
  final bool started;
  final bool loading;
  final bool done;

  UserPostsMoreState copyWith({List<Post>? items, String? cursor, bool? started, bool? loading, bool? done}) =>
      UserPostsMoreState(items: items ?? this.items, cursor: cursor ?? this.cursor, started: started ?? this.started, loading: loading ?? this.loading, done: done ?? this.done);
}

class UserPostsMore extends Notifier<UserPostsMoreState> {
  UserPostsMore(this.key);
  final UserPostsKey key;

  @override
  UserPostsMoreState build() {
    // 最初のページを読み直したら、続きも捨てる。
    ref.watch(userPostsProvider(key).select((p) => p.value?.nextCursor));
    return const UserPostsMoreState();
  }

  Future<void> load() async {
    final first = ref.read(userPostsProvider(key)).value;
    if (first == null || state.loading || state.done) return;
    final cursor = state.started ? state.cursor : first.nextCursor;
    if (cursor == null || cursor.isEmpty) {
      state = state.copyWith(done: true);
      return;
    }
    final s = ref.read(sessionForAccountProvider(key.account));
    if (s == null) return;
    state = state.copyWith(loading: true, started: true);
    try {
      final page = await s.userPosts(key.id, filter: key.filter, cursor: cursor, limit: userPostsPageSize(s));
      if (!ref.mounted) return;
      final gate = ref.read(childGateProvider);
      final seen = {for (final p in [...first.items, ...state.items]) p.id};
      final fresh = [for (final p in gate.supervised ? gate.filterPosts(page.items) : page.items) if (!seen.contains(p.id)) p];
      final next = page.nextCursor;
      state = UserPostsMoreState(items: [...state.items, ...fresh], cursor: next, started: true, done: next == null || next.isEmpty || next == cursor || page.items.isEmpty);
    } catch (_) {
      if (ref.mounted) state = state.copyWith(loading: false);
    }
  }
}

final userPostsMoreProvider = NotifierProvider.autoDispose.family<UserPostsMore, UserPostsMoreState, UserPostsKey>(UserPostsMore.new);

final followsProvider = FutureProvider.autoDispose.family<Page<UserSummary>, ({String id, bool followers, String? account})>((ref, k) async {
  final s = ref.watch(sessionForAccountProvider(k.account));
  if (s == null) return Page.empty();
  final page = k.followers ? await s.followers(k.id, limit: 50) : await s.following(k.id, limit: 50);
  await ref.read(userListHelperProvider).primeRelationships(page.items.map((u) => u.id), account: k.account);
  return page;
});

final followRequestsProvider = FutureProvider.autoDispose<List<FollowRequest>>((ref) async {
  final s = ref.watch(currentSnsSessionProvider);
  if (s == null) return const [];
  return s.followRequests();
});

final mutedUsersProvider = FutureProvider.autoDispose<Page<UserSummary>>((ref) async {
  final s = ref.watch(currentSnsSessionProvider);
  if (s == null) return Page.empty();
  return s.mutedUsers(limit: 50);
});

final blockedUsersProvider = FutureProvider.autoDispose<Page<UserSummary>>((ref) async {
  final s = ref.watch(currentSnsSessionProvider);
  if (s == null) return Page.empty();
  return s.blockedUsers(limit: 50);
});
