import 'dart:typed_data';

import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_store/rasq_store.dart' show FollowState;

import 'action.dart';
import 'server_info.dart' show ServerAd;
import 'timeline.dart';

/// Authenticated API surface for one account.
///
/// Everything returns host models; action state flows back through
/// [ActionResult] → `ActionStateStore` (状態はDSLの外).
/// Unsupported capabilities throw [UnsupportedError]; the host hides the UI.
abstract class SnsSession {
  AccountId get account;
  String get pluginId;

  /// Timelines this account can show, in display order.
  List<TimelineKind> get timelines;

  /// Action-bar buttons for posts of this account.
  List<ActionDescriptor> get actions;

  Future<UserSummary> me();
  Future<Page<Post>> timeline(TimelineKind kind, {String? cursor, int limit = 20});
  Future<Post> post(String id);
  Future<Thread> thread(String id);
  Future<Post> createPost(NewPost draft);

  /// [createPost] と同じ投稿をし、プラグインが添えた**利用者への知らせ**([SnsNotice])も返す
  /// (契約 v0.25、D-500)。送った後に知らせを出すコンポーザーはこちらを呼ぶ。
  /// 既定([SnsSessionBase])は [createPost] を呼んで知らせ無しで返す。
  Future<SentPost> createPostWithNotice(NewPost draft);
  Future<void> deletePost(String id);

  /// Performs [actionId] on [postId]. `args` carries e.g. the reaction emoji.
  Future<ActionResult> performAction(String actionId, String postId, {Map<String, Object?> args = const {}});

  /// 投票する(契約 v0.29 `sns.vote`、D-645)。[choices] = 0 から数えた選択肢の番号。返すのは投票した後の投票。
  /// 投票の口が無ければ [UnsupportedError]。
  Future<Poll> vote(String postId, Set<int> choices);

  /// Current state of every action for a batch of posts (after a fetch).
  /// Default derives from [Post.counts]; plugins override for done flags.
  Future<Map<String, Map<String, ActionResult>>> actionStates(List<Post> posts) async => defaultActionStates(actions, posts);

  Future<Page<NotificationItem>> notifications({String? cursor, int limit = 20});
  Future<void> markNotificationsRead();

  /// サーバーの管理者が出している広告 (D-438、Misskey の `meta.ads`)。持たない SNS は空。
  Future<List<ServerAd>> serverAds();

  Future<UserProfile> user(String id);
  Future<UserProfile?> userByHandle(String handle, {String? host});
  Future<Page<Post>> userPosts(String id, {String? cursor, int limit = 20, UserPostsFilter filter = UserPostsFilter.posts});

  // --- フォロー申請 / ミュート・ブロック一覧 ---
  Future<List<FollowRequest>> followRequests();
  Future<void> acceptFollowRequest(String userId);
  Future<void> rejectFollowRequest(String userId);
  Future<Page<UserSummary>> mutedUsers({String? cursor, int limit = 30});
  Future<Page<UserSummary>> blockedUsers({String? cursor, int limit = 30});
  Future<void> reportUser(String userId, String comment);

  // --- プロフィール編集 ---
  Future<UserProfile> updateProfile(ProfileUpdate update);

  // --- ミュートワード (D-615) ---
  /// SNS のミュートワードを読み書きできるか。false なら [mutedWords] / [setMutedWords] は unsupported。
  bool get supportsMutedWords;

  /// SNS のミュートワード。1 行 = 1 件: 空白で区切った語は「全部を含む」、`/…/` は正規表現(Misskey の mutedWords と同じ考え方)。
  Future<List<String>> mutedWords();

  /// SNS のミュートワードを [lines] で置き換える([mutedWords] と同じ形)。
  Future<void> setMutedWords(List<String> lines);

  // --- サーバーからのお知らせ (D-657) ---
  /// SNS のサーバーからのお知らせを読めるか。false なら [announcements] / [markAnnouncementRead] は unsupported。
  bool get supportsAnnouncements;

  /// いま有効なお知らせ(新しい順)。
  Future<List<SnsAnnouncement>> announcements();

  /// お知らせを既読にする(SNS の側に残る)。
  Future<void> markAnnouncementRead(String id);

  // --- リスト / ブックマーク(お気に入り) ---
  Future<List<UserListInfo>> lists();

  /// カスタムフィードの検索 (D-194: Bluesky のフィードジェネレーター。持たない SNS は unsupported)。
  Future<List<FeedInfo>> searchFeeds(String query, {int limit = 20});

  /// 保存済み / ピン留めのカスタムフィード (D-195: リストページの「カスタムフィード」欄)。
  Future<List<FeedInfo>> savedFeeds();

  /// カスタムフィードを保存する / 保存から外す (D-227: フィード行・フィード TL の「フィードを保存」)。
  /// 戻り値 = 保存後の保存済みフィード。持たない SNS は unsupported。
  Future<List<FeedInfo>> saveFeed(String uri, {bool on = true});
  Future<UserListInfo> listInfo(String listId);
  Future<List<UserSummary>> listMembers(String listId);
  Future<UserListInfo> createList(String name);
  Future<void> addToList(String listId, String userId);

  /// リノート(ブースト)のミュート (2026-11-26)。対応している SNS だけ([supportsRenoteMute])。
  bool get supportsRenoteMute;
  Future<void> setRenoteMuted(String userId, bool muted);

  /// アンテナ (Misskey、2026-11-26)。対応している SNS だけ([supportsAntennas])。[addToAntenna] は「ユーザーを指定」のアンテナに足す。
  bool get supportsAntennas;
  Future<List<({String id, String name})>> antennas();
  Future<void> addToAntenna(String antennaId, UserSummary user);
  Future<void> removeFromList(String listId, String userId);
  Future<Page<Post>> favorites({String? cursor, int limit = 20});

  /// 自分がリアクションした投稿 (D-103: ノードの取得口)。非対応 SNS は
  /// [UnsupportedError]。
  Future<Page<Post>> reactedPosts({String? cursor, int limit = 20});

  // --- クリップ (D-032: SNS ネイティブ側。ホスト横断クリップはホスト実装) ---
  /// [userId] のクリップ一覧(null = 自分)。他ユーザーは公開クリップのみ。
  /// 非対応 SNS は [UnsupportedError] → ホストがタブ/メニューを隠す。
  Future<List<ClipInfo>> clips({String? userId});
  Future<ClipInfo> clipInfo(String clipId);
  Future<Page<Post>> clipNotes(String clipId, {String? cursor, int limit = 20});
  Future<ClipInfo> createClip(String name, {String? description, bool isPublic = false});
  Future<void> deleteClip(String clipId);
  Future<void> addToClip(String clipId, String postId);
  Future<void> removeFromClip(String clipId, String postId);

  /// [userId] の Play(Misskey Flash 等)一覧 (D-039)。RASQ 内では実行せず
  /// **外部リンク**として表示する。非対応 SNS は [UnsupportedError]。
  Future<List<PlayInfo>> userPlays(String userId);
  Future<Page<UserSummary>> followers(String id, {String? cursor, int limit = 20});
  Future<Page<UserSummary>> following(String id, {String? cursor, int limit = 20});

  /// [id] をフォローしている人のうち、自分がフォローしている人 (契約 v0.33 `sns.knownFollowers`、D-956)。
  /// Mastodon = `/api/v1/accounts/familiar_followers`、Bluesky = `app.bsky.graph.getKnownFollowers`。
  /// 口の無い SNS (Misskey など) は [UnsupportedError](呼び出し側が自分のフォローとの重なりを数える)。
  Future<KnownFollowersPage> knownFollowers(String id, {int limit = 20});
  Future<FollowState> relationship(String userId);
  Future<FollowState> setFollowing(String userId, bool following);
  Future<FollowState> setMuted(String userId, bool muted);
  Future<FollowState> setBlocked(String userId, bool blocked);

  Future<Page<Post>> searchPosts(String query, {String? cursor, int limit = 20});

  /// 投稿の URL(ほかのサーバーの投稿も)から、このアカウントのサーバーでの投稿を引く (D-722)。Misskey は `ap/show`
  /// (連合先の投稿をそのサーバーに取り込んで返す)。できない SNS / 見つからなければ null。
  Future<Post?> resolvePostByUrl(Uri url);
  Future<Page<UserSummary>> searchUsers(String query, {String? cursor, int limit = 20});

  /// ハッシュタグの候補 (D-475: コンポーザーの `#` の補完。`@` の補完の [searchUsers] と同じ口)。
  /// [query] は打っている途中のタグ(`#` 無し)、戻りのタグにも `#` は付けない。
  /// 境界は `sns.search {kind: hashtags}`。非対応 SNS は [UnsupportedError](ホストは候補を出さないだけ)。
  Future<List<TrendTag>> searchHashtags(String query, {int limit = 10});

  /// Resolves custom emoji shortcode → image URL (MFM / Mastodon custom emoji).
  Future<Uri?> emojiUrl(String shortcode);

  // --- リアクション / リノート一覧 ---
  Future<Page<ReactionEntry>> reactions(String postId, {String? type, String? cursor, int limit = 30});
  Future<Page<UserSummary>> reposters(String postId, {String? cursor, int limit = 30});

  /// 引用ノート一覧 (D-070: スレッド画面/リアクション画面の「共有(引用
  /// ノート)」欄)。
  Future<Page<Post>> quotes(String postId, {String? cursor, int limit = 30});

  // --- ユーザー一括 ---
  Future<List<UserProfile>> users(List<String> ids);
  Future<Map<String, FollowState>> relationships(List<String> userIds);

  // --- プラグイン設定 (D-044: rasq.settings-page/1) ---
  /// ローカル保存ページ(source: local)の値をセッションへ反映する。ホストが
  /// 値の変更毎(+ 最初のタイムライン取得前)に呼ぶ。[values] は defaults
  /// マージ済み。既定は no-op — 設定を持たないプラグインはそのままでよい。
  Future<void> applySettings(String area, Map<String, Object?> values) async {}

  /// remote ページ(source: "remote")の現在値(サーバー側設定)。
  Future<Map<String, Object?>> settingsRead(String area) => throw UnsupportedError('$pluginId does not support settingsRead');

  // --- アイコンフレーム (D-892、Misskey のアイコンデコレーション) ---
  /// 選べるアイコンフレーム。持たない SNS は [UnsupportedError](ホストは欄を出さない)。
  Future<List<AvatarDecorationOption>> avatarDecorationOptions() => throw UnsupportedError('$pluginId does not support avatar decorations');

  /// 自分のアイコンフレームを替える(空 = 外す)。戻り値 = 替えたあとの自分のフレーム。
  Future<List<AvatarDecoration>> setAvatarDecorations(List<AvatarDecoration> decorations) => throw UnsupportedError('$pluginId does not support avatar decorations');

  /// remote ページの 1 キー書き込み。戻り値 = 書き込み後の最新値マップ。
  Future<Map<String, Object?>> settingsWrite(String area, String key, Object? value) => throw UnsupportedError('$pluginId does not support settingsWrite');

  // --- コンポーザー ---
  int get maxPostLength;
  int get maxPostAttachments;
  Future<void> ensurePostCapabilities();
  Future<MediaItem> uploadMedia(Uint8List bytes, String filename, {String? mimeType, bool sensitive = false, String? alt});
  Future<List<EmojiInfo>> customEmojis();

  // --- トレンド (phase-1 sample: sourced from the SNS itself) ---
  Future<List<TrendTag>> trendingTags();

  // --- DM (限定公開投稿をDM扱い + ネイティブChat) ---
  Future<List<DmRoom>> dmRooms();
  Future<Post> sendDm(DmRoom room, NewPost draft);

  /// [sendDm] の知らせ付き(契約 v0.25、[createPostWithNotice] と同じ)。
  Future<SentPost> sendDmWithNotice(DmRoom room, NewPost draft);

  Future<void> close();
}

/// [SnsSession.knownFollowers] の答え (D-956)。[total] = SNS が数えた全体の人数(Bluesky の
/// `viewer.knownFollowers.count`)。分からなければ null([users] の数で代える)。
class KnownFollowersPage {
  const KnownFollowersPage({required this.users, this.total});
  final List<UserSummary> users;
  final int? total;
}

/// 投稿は**できた**が、利用者に知らせたいこと(rasq-sdk-sample PROTOCOL.md §4.3、契約 v0.25、D-500)。
/// 例: Mastodon が引用を持たないサーバーで、引用の代わりに引用元の URL を本文に付けて送った。
class SnsNotice {
  const SnsNotice({required this.code, required this.message});

  /// 言語に依らない機械向けの id(`quote.fallbackUrl` など)。ホストは知らない値でも [message] を出す。
  final String code;

  /// 利用者に見せる 1 文(プラグインが `args.locale` の言語で引いたもの)。
  final String message;

  /// ワイヤの `notice`(`{code, message}`)から。無い・形が違う・文が空なら null(何も出さない)。
  static SnsNotice? fromWire(Object? wire) {
    if (wire is! Map) return null;
    final message = wire['message'];
    if (message is! String || message.trim().isEmpty) return null;
    final code = wire['code'];
    return SnsNotice(code: code is String ? code : '', message: message.trim());
  }

  @override
  String toString() => 'SnsNotice($code: $message)';
}

/// [SnsSession.createPostWithNotice] / [SnsSession.sendDmWithNotice] の答え: 作られた投稿と、あれば知らせ。
class SentPost {
  const SentPost(this.post, {this.notice});

  final Post post;
  final SnsNotice? notice;
}

/// Filter for [SnsSession.userPosts] (ユーザーページのタブ).
/// [posts] = ノート(返信・引用を除く)、[replies] = 返信のみ(返信TL)、
/// [quotes] = 引用のみ(引用TL)— 返信と引用はそれぞれの TL へ振り分ける
/// (D-069)。[withReplies] = ノート + 返信の混在(旧来の互換)。
enum UserPostsFilter { posts, withReplies, replies, media, quotes }

/// Well-known dynamic timeline ids understood by adapters via [SnsSession.timeline]:
/// `tag:{tag}` (トレンドTL), `dm:{peerUserId}` (DMルーム), `featured` (Today).
abstract final class DynamicTimelines {
  static TimelineKind tag(String tag) => TimelineKind('tag:$tag', '#$tag');
  static TimelineKind dm(String peerUserId) => TimelineKind('dm:$peerUserId', 'DM', extensible: false);
  static TimelineKind chat(String peerUserId) => TimelineKind('chat:$peerUserId', 'Chat', extensible: false);
  static TimelineKind forRoom(DmRoom room) => room.kind == DmRoomKind.chat ? chat(room.peer.id) : dm(room.peer.id);
  static const featured = TimelineKind('featured', 'Today', extensible: false);
}

/// Convenience base: every method throws [UnsupportedError] so adapters only
/// implement what the backend offers.
abstract class SnsSessionBase implements SnsSession {
  Never _unsupported(String what) => throw UnsupportedError('$pluginId does not support $what');

  @override
  List<TimelineKind> get timelines => const [TimelineKind.home];
  @override
  List<ActionDescriptor> get actions => const [];
  @override
  Future<UserSummary> me() => _unsupported('me');
  @override
  Future<Page<Post>> timeline(TimelineKind kind, {String? cursor, int limit = 20}) => _unsupported('timeline');
  @override
  Future<Post> post(String id) => _unsupported('post');
  @override
  Future<Thread> thread(String id) => _unsupported('thread');
  @override
  Future<Poll> vote(String postId, Set<int> choices) => _unsupported('vote');
  @override
  Future<KnownFollowersPage> knownFollowers(String id, {int limit = 20}) => _unsupported('knownFollowers');
  @override
  Future<Post> createPost(NewPost draft) => _unsupported('createPost');
  @override
  Future<SentPost> createPostWithNotice(NewPost draft) async => SentPost(await createPost(draft));
  @override
  Future<void> deletePost(String id) => _unsupported('deletePost');
  @override
  Future<ActionResult> performAction(String actionId, String postId, {Map<String, Object?> args = const {}}) => _unsupported('performAction');
  @override
  Future<Map<String, Map<String, ActionResult>>> actionStates(List<Post> posts) async => defaultActionStates(actions, posts);
  @override
  Future<Page<NotificationItem>> notifications({String? cursor, int limit = 20}) => _unsupported('notifications');
  @override
  Future<void> markNotificationsRead() => _unsupported('markNotificationsRead');
  @override
  Future<List<ServerAd>> serverAds() async => const [];
  @override
  Future<UserProfile> user(String id) => _unsupported('user');
  @override
  Future<UserProfile?> userByHandle(String handle, {String? host}) => _unsupported('userByHandle');
  @override
  Future<Page<Post>> userPosts(String id, {String? cursor, int limit = 20, UserPostsFilter filter = UserPostsFilter.posts}) => _unsupported('userPosts');
  @override
  Future<List<FollowRequest>> followRequests() => _unsupported('followRequests');
  @override
  Future<void> acceptFollowRequest(String userId) => _unsupported('acceptFollowRequest');
  @override
  Future<void> rejectFollowRequest(String userId) => _unsupported('rejectFollowRequest');
  @override
  Future<Page<UserSummary>> mutedUsers({String? cursor, int limit = 30}) => _unsupported('mutedUsers');
  @override
  Future<Page<UserSummary>> blockedUsers({String? cursor, int limit = 30}) => _unsupported('blockedUsers');
  @override
  Future<void> reportUser(String userId, String comment) => _unsupported('reportUser');
  @override
  Future<UserProfile> updateProfile(ProfileUpdate update) => _unsupported('updateProfile');
  @override
  bool get supportsMutedWords => false;
  @override
  Future<List<String>> mutedWords() => _unsupported('mutedWords');
  @override
  Future<void> setMutedWords(List<String> lines) => _unsupported('setMutedWords');
  @override
  bool get supportsAnnouncements => false;
  @override
  Future<List<SnsAnnouncement>> announcements() => _unsupported('announcements');
  @override
  Future<void> markAnnouncementRead(String id) => _unsupported('markAnnouncementRead');
  @override
  Future<List<UserListInfo>> lists() => _unsupported('lists');
  @override
  Future<List<FeedInfo>> searchFeeds(String query, {int limit = 20}) => _unsupported('searchFeeds');
  @override
  Future<List<FeedInfo>> savedFeeds() => _unsupported('savedFeeds');
  @override
  Future<List<FeedInfo>> saveFeed(String uri, {bool on = true}) => _unsupported('saveFeed');
  @override
  Future<UserListInfo> listInfo(String listId) => _unsupported('listInfo');
  @override
  Future<List<UserSummary>> listMembers(String listId) => _unsupported('listMembers');
  @override
  Future<UserListInfo> createList(String name) => _unsupported('createList');
  @override
  Future<void> addToList(String listId, String userId) => _unsupported('addToList');
  @override
  bool get supportsRenoteMute => false;
  @override
  Future<void> setRenoteMuted(String userId, bool muted) => _unsupported('setRenoteMuted');
  @override
  bool get supportsAntennas => false;
  @override
  Future<List<({String id, String name})>> antennas() => _unsupported('antennas');
  @override
  Future<void> addToAntenna(String antennaId, UserSummary user) => _unsupported('addToAntenna');
  @override
  Future<void> removeFromList(String listId, String userId) => _unsupported('removeFromList');
  @override
  Future<Page<Post>> favorites({String? cursor, int limit = 20}) => _unsupported('favorites');
  @override
  Future<Page<Post>> reactedPosts({String? cursor, int limit = 20}) => _unsupported('reactedPosts');
  @override
  Future<List<ClipInfo>> clips({String? userId}) => _unsupported('clips');
  @override
  Future<ClipInfo> clipInfo(String clipId) => _unsupported('clipInfo');
  @override
  Future<Page<Post>> clipNotes(String clipId, {String? cursor, int limit = 20}) => _unsupported('clipNotes');
  @override
  Future<ClipInfo> createClip(String name, {String? description, bool isPublic = false}) => _unsupported('createClip');
  @override
  Future<void> deleteClip(String clipId) => _unsupported('deleteClip');
  @override
  Future<void> addToClip(String clipId, String postId) => _unsupported('addToClip');
  @override
  Future<void> removeFromClip(String clipId, String postId) => _unsupported('removeFromClip');
  @override
  Future<List<PlayInfo>> userPlays(String userId) => _unsupported('userPlays');
  @override
  Future<Page<UserSummary>> followers(String id, {String? cursor, int limit = 20}) => _unsupported('followers');
  @override
  Future<Page<UserSummary>> following(String id, {String? cursor, int limit = 20}) => _unsupported('following');
  @override
  Future<FollowState> relationship(String userId) => _unsupported('relationship');
  @override
  Future<FollowState> setFollowing(String userId, bool following) => _unsupported('setFollowing');
  @override
  Future<FollowState> setMuted(String userId, bool muted) => _unsupported('setMuted');
  @override
  Future<FollowState> setBlocked(String userId, bool blocked) => _unsupported('setBlocked');
  @override
  Future<Page<Post>> searchPosts(String query, {String? cursor, int limit = 20}) => _unsupported('searchPosts');

  @override
  Future<Post?> resolvePostByUrl(Uri url) async => null;
  @override
  Future<Page<UserSummary>> searchUsers(String query, {String? cursor, int limit = 20}) => _unsupported('searchUsers');
  @override
  Future<List<TrendTag>> searchHashtags(String query, {int limit = 10}) => _unsupported('searchHashtags');
  @override
  Future<Uri?> emojiUrl(String shortcode) async => null;
  @override
  Future<Page<ReactionEntry>> reactions(String postId, {String? type, String? cursor, int limit = 30}) => _unsupported('reactions');
  @override
  Future<Page<UserSummary>> reposters(String postId, {String? cursor, int limit = 30}) => _unsupported('reposters');
  @override
  Future<Page<Post>> quotes(String postId, {String? cursor, int limit = 30}) => _unsupported('quotes');
  @override
  Future<List<UserProfile>> users(List<String> ids) => _unsupported('users');
  @override
  Future<Map<String, FollowState>> relationships(List<String> userIds) => _unsupported('relationships');
  @override
  Future<void> applySettings(String area, Map<String, Object?> values) async {}
  @override
  Future<Map<String, Object?>> settingsRead(String area) => _unsupported('settingsRead');
  @override
  Future<Map<String, Object?>> settingsWrite(String area, String key, Object? value) => _unsupported('settingsWrite');
  @override
  Future<List<AvatarDecorationOption>> avatarDecorationOptions() => _unsupported('avatarDecorationOptions');
  @override
  Future<List<AvatarDecoration>> setAvatarDecorations(List<AvatarDecoration> decorations) => _unsupported('setAvatarDecorations');
  @override
  int get maxPostLength => 500;
  @override
  int get maxPostAttachments => account.kind == SnsKind.misskey ? 16 : 4;
  @override
  Future<void> ensurePostCapabilities() async {}
  @override
  Future<MediaItem> uploadMedia(Uint8List bytes, String filename, {String? mimeType, bool sensitive = false, String? alt}) => _unsupported('uploadMedia');
  @override
  Future<List<EmojiInfo>> customEmojis() async => const [];
  @override
  Future<List<TrendTag>> trendingTags() => _unsupported('trendingTags');
  @override
  Future<List<DmRoom>> dmRooms() => _unsupported('dmRooms');
  @override
  Future<Post> sendDm(DmRoom room, NewPost draft) => _unsupported('sendDm');
  @override
  Future<SentPost> sendDmWithNotice(DmRoom room, NewPost draft) async => SentPost(await sendDm(room, draft));
  @override
  Future<void> close() async {}
}

/// [SnsSession.actionStates] の既定: 件数は [Post.counts] から。**リアクションは [Post.myReaction] から「済み」とアイコンを出す**
/// (D-281: これが無いと、スレッド画面を開くたびに「未リアクション・アイコンなし」で上書きされ、ボタンが予測表示に戻っていた)。
Map<String, Map<String, ActionResult>> defaultActionStates(List<ActionDescriptor> actions, List<Post> posts) => {
      for (final p in posts)
        p.id: {
          for (final a in actions)
            a.id: a.genreTag == 'Reaction' && p.myReaction != null
                ? ActionResult(
                    done: true,
                    count: p.counts[a.id],
                    icon: !p.myReaction!.startsWith(':') ? ActionIcon.text(p.myReaction!) : (p.reactionEmojis[p.myReaction!] == null ? null : ActionIcon.url(p.reactionEmojis[p.myReaction!]!)),
                  )
                : ActionResult(done: false, count: p.counts[a.id]),
        },
    };

/// Optional account-scoped achievement API implemented by supporting plugins.
abstract interface class AchievementSession {
  Future<AccountAchievements> achievements();
  Future<void> claimAchievement(String name);
}
