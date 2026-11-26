import 'package:meta/meta.dart';

import 'account.dart';
import 'media.dart';
import 'user.dart';

/// A poll attached to a post. Display state machine (未投票 / 投票済み / 期限切れ)
/// is derived by the store, the component only receives props.
@immutable
class Poll {
  const Poll({required this.options, this.multiple = false, this.expiresAt, this.votedIndices = const {}, this.canVote = true, this.countsHidden = false});

  final List<PollOption> options;
  final bool multiple;
  final DateTime? expiresAt;
  final Set<int> votedIndices;

  /// 閲覧者が投票できるか(契約 v0.29)。自分の投票などは false = 結果を出す。
  final bool canVote;

  /// いまは票数が伏せてある(契約 v0.29。Mastodon の「締め切りまで票数を隠す」)。[PollOption.votes] を読まない。
  final bool countsHidden;

  bool get voted => votedIndices.isNotEmpty;
  bool isExpired(DateTime now) => expiresAt != null && now.isAfter(expiresAt!);
  bool showsResults(DateTime now) => voted || !canVote || isExpired(now);
  int get totalVotes => options.fold(0, (a, o) => a + o.votes);
}

@immutable
class PollOption {
  const PollOption({required this.text, this.votes = 0, this.imageUrl});
  final String text;
  final int votes;
  final Uri? imageUrl;
}

enum PostSource { note, chatMessage }

/// Minimal post model for phase-1 milestones M0–M2.
/// Body text is kept as raw source plus a plugin-declared [bodyFormat]
/// (plain / mfm / html) — the RSL span tree is built by the renderer.
@immutable
class Post {
  const Post({
    required this.id,
    required this.account,
    required this.author,
    required this.createdAt,
    required this.body,
    this.bodyFormat = 'plain',
    this.contentWarning,
    this.media = const [],
    this.poll,
    this.quote,
    this.replyTo,
    this.replyToId,
    this.repostedBy,
    this.linkUrl,
    this.counts = const {},
    this.visibility,
    this.localOnly = false,
    this.directToIds = const [],
    this.reactions = const {},
    this.reactionEmojis = const {},
    this.emojis = const {},
    this.myReaction,
    this.reactionAcceptance,
    this.source = PostSource.note,
    this.url,
  });

  final String id;

  /// The viewing account this post was fetched for (keys per-account state).
  final AccountId account;
  final UserSummary author;
  final DateTime createdAt;
  final String body;
  final String bodyFormat;
  final String? contentWarning;
  final List<MediaItem> media;
  final Poll? poll;
  final Post? quote;

  /// リプライ元投稿 (D-069)。TL・リプライ欄では省略タイル
  /// (ワイヤーフレーム p.5「1件の添付リンク」の形)で上に表示する。
  final Post? replyTo;

  /// リプライ元の id([replyTo] 本体が来ない SNS/文脈でも判定に使える)。
  final String? replyToId;
  final UserSummary? repostedBy;
  final Uri? linkUrl;

  /// Action counts keyed by action id (e.g. `reply`, `repost`, `like`).
  final Map<String, int> counts;

  /// Plugin visibility string (`public` / `home` / `followers` / `specified` …).
  final String? visibility;

  /// 連合しない投稿 (Misskey `localOnly`)。返信/引用は連合可視性を親より
  /// 広げられないため、コンポーザーが継承判定に使う (D-047)。
  final bool localOnly;

  /// Recipient user ids for direct posts (Misskey `visibleUserIds`).
  final List<String> directToIds;

  bool get isDirect => visibility == 'specified' || visibility == 'direct';

  /// Per-reaction counts (`👍` → 3, `:blobcat:` → 1), display order preserved.
  final Map<String, int> reactions;

  /// Image URLs for custom-emoji reactions keyed by reaction string.
  final Map<String, Uri> reactionEmojis;

  /// 本文と注釈のカスタム絵文字(ショートコード → 画像の URL、D-706)。ほかのサーバーの投稿の絵文字は、そのサーバーの
  /// 一覧に無いので投稿が持ってくる(Misskey のノートの `emojis`)。ショートコードは `name` と `name@host` の両方で引ける。
  final Map<String, Uri> emojis;

  /// Viewer's own reaction, if any.
  final String? myReaction;

  /// どのリアクションを受けるか (D-321: Misskey の `reactionAcceptance`。`likeOnly` / `likeOnlyForRemote` … / null = 何でも)。
  /// 「いいねのみ」の投稿では、ホストがチップとピッカーを出さない。持たない SNS は null。
  final String? reactionAcceptance;

  /// Where this post came from (normal note vs. chat message).
  final PostSource source;

  int get reactionTotal => reactions.values.fold(0, (a, b) => a + b);

  /// Canonical web URL of the post (リンクをコピー / 共有).
  final Uri? url;

  /// 投稿加工プラグイン (D-083 `post.transform`) が本文/注釈を差し替える
  /// ときに使う(他フィールドは加工対象外)。
  Post copyWith({String? body, String? contentWarning}) => Post(
        id: id,
        account: account,
        author: author,
        createdAt: createdAt,
        body: body ?? this.body,
        bodyFormat: bodyFormat,
        contentWarning: contentWarning ?? this.contentWarning,
        media: media,
        poll: poll,
        quote: quote,
        replyTo: replyTo,
        replyToId: replyToId,
        repostedBy: repostedBy,
        linkUrl: linkUrl,
        counts: counts,
        visibility: visibility,
        localOnly: localOnly,
        directToIds: directToIds,
        reactions: reactions,
        reactionEmojis: reactionEmojis,
        emojis: emojis,
        myReaction: myReaction,
        reactionAcceptance: reactionAcceptance,
        source: source,
        url: url,
      );

  /// Store key: `accountKey:postId`.
  String get key => '${account.key}:$id';

  @override
  bool operator ==(Object other) => other is Post && other.key == key;

  @override
  int get hashCode => key.hashCode;
}
