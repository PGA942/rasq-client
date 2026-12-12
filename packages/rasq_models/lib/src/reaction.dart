import 'package:meta/meta.dart';

import 'user.dart';

/// One user's reaction on a post (リアクションを表示).
@immutable
class ReactionEntry {
  const ReactionEntry({required this.id, required this.user, required this.reaction, required this.createdAt, this.emojiUrl});
  final String id;
  final UserSummary user;

  /// Reaction string: unicode emoji or `:shortcode:` / `:shortcode@host:`.
  final String reaction;
  final DateTime createdAt;
  final Uri? emojiUrl;
}

/// Custom emoji available for composing / reacting.
@immutable
class EmojiInfo {
  const EmojiInfo({required this.name, required this.url, this.category, this.aliases = const []});
  final String name;
  final Uri url;
  final String? category;
  final List<String> aliases;
}

/// 投稿のリアクションの、サーバーの今の状態 (D-898)。リアクションを付けた / 付け直した / 外した後にサーバーから読み直したもの。
/// 投稿 ([Post.reactions] / [Post.myReaction]) は取得したときのままなので、付け直し(誤爆の修正)の後もチップに元のリアクションが
/// 残っていた。アクションの結果としてこれを返し、ホストはチップをこちらで描く。
@immutable
class ReactionSnapshot {
  const ReactionSnapshot({this.reactions = const {}, this.emojis = const {}, this.mine});
  final Map<String, int> reactions;
  final Map<String, Uri> emojis;

  /// 見ている人のリアクション(無ければ null)。
  final String? mine;

  @override
  bool operator ==(Object other) =>
      other is ReactionSnapshot && other.mine == mine && _mapEquals(other.reactions, reactions) && _mapEquals(other.emojis, emojis);

  @override
  int get hashCode => Object.hash(mine, Object.hashAllUnordered(reactions.entries.map((e) => Object.hash(e.key, e.value))), emojis.length);

  static bool _mapEquals<K, V>(Map<K, V> a, Map<K, V> b) {
    if (a.length != b.length) return false;
    for (final e in a.entries) {
      if (!b.containsKey(e.key) || b[e.key] != e.value) return false;
    }
    return true;
  }
}
