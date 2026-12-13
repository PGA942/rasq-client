import 'package:flutter/foundation.dart';
import 'package:rasq_models/rasq_models.dart';

/// DM の表示の設定 (D-910)。設定エリア `dm.view`。
const dmViewArea = 'dm.view';

/// 新しいメッセージを下に(古い順に上から)並べる。既定は今まで通り、新しいのが上。
const dmViewNewestBottomKey = 'newestBottom';

/// 前の表示(投稿の形をそのまま縦に並べる)。既定は Discord のような表示。
const dmViewLegacyKey = 'legacy';

/// 続きのメッセージとまとめる間隔 (D-910)。
const dmContinueWithin = Duration(minutes: 1);

/// 元の流れ(スレッド)ごとに分けて出す SNS (D-910): Fediverse(Misskey / Mastodon)の DM は投稿への返信でできていて、
/// 1 人の相手とのあいだに話の流れがいくつもできる。Bluesky / mixi2 の DM は 1 本の会話。
bool dmSplitsByBranch(SnsKind kind) => kind == SnsKind.misskey || kind == SnsKind.mastodon;

/// 1 本の流れ(古い順)。
@immutable
class DmBranch {
  const DmBranch(this.messages, {this.root});
  final List<Post> messages;

  /// 流れの大元の投稿 (D-913)。読み込んでいなければ、サーバーから引いたもの(引けなければ null)。
  final Post? root;
  Post get latest => messages.last;
  String get key => messages.first.key;
}

String? _parentId(Post p) => p.replyToId ?? p.replyTo?.id;

/// [posts](新しい順でも古い順でもよい)を流れに分ける。[split] = false なら 1 本。返信でつながっていない 1 通ずつのメッセージは
/// 1 本の流れにまとめる。流れは古い順、流れどうしは
/// [newestBottom] に合わせて、最後のメッセージが新しいものが上(false)/ 下(true)。
/// [roots] = 読み込んである中で親がいない返信の、大元の投稿 (D-913、投稿の id → サーバーから引いたスレッドの根)。同じ根に
/// つながる流れは 1 つの枠にまとめる(途中の投稿を読み込んでいなくても)。
List<DmBranch> dmBranches(List<Post> posts, {required bool split, bool newestBottom = false, Map<String, Post> roots = const {}}) {
  final sorted = [...posts]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  if (sorted.isEmpty) return const [];
  if (!split) return [DmBranch(sorted)];
  final byId = {for (final p in sorted) p.id: p};
  // 読み込んである中で、返信をたどった根。
  String rootOf(Post p) {
    var cur = p;
    final seen = <String>{};
    while (true) {
      final parent = _parentId(cur);
      final next = parent == null ? null : byId[parent];
      if (next == null || !seen.add(next.id)) {
        // 親を読み込んでいない返信: サーバーから引いた大元、無ければ埋め込まれた親(replyTo)。
        if (parent != null) return roots[cur.id]?.id ?? parent;
        return cur.id;
      }
      cur = next;
    }
  }

  final groups = <String, List<Post>>{};
  for (final p in sorted) {
    (groups[rootOf(p)] ??= []).add(p);
  }
  // 返信の付かなかった 1 通だけの流れは、ふつうの会話として 1 本にまとめる(枠に分けるのは、返信でつながった流れだけ)。
  final loose = [for (final e in groups.entries) if (e.value.length == 1) ...e.value]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  Post? rootPost(String rootId, List<Post> g) => byId[rootId] ?? [for (final p in g) ?roots[p.id]].where((r) => r.id == rootId).firstOrNull ?? g.first.replyTo;
  final out = [
    for (final e in groups.entries) if (e.value.length > 1) DmBranch(e.value, root: rootPost(e.key, e.value)),
    if (loose.isNotEmpty) DmBranch(loose),
  ];
  out.sort((a, b) => newestBottom ? a.latest.createdAt.compareTo(b.latest.createdAt) : b.latest.createdAt.compareTo(a.latest.createdAt));
  return out;
}

/// [cur] が、すぐ前([prev]、古い順で 1 つ前)の続きか (D-910): 同じ人が 1 分以内に送ったもの。返信には使わない
/// (すぐ前のメッセージへの返信は、流れの続きなのでまとめる。それより前のメッセージへの返信はまとめない)。
/// 大元を引く必要がある投稿 (D-913): 返信なのに、親を読み込んでいないもの。
List<Post> dmOrphanReplies(List<Post> posts) {
  final ids = {for (final p in posts) p.id};
  return [for (final p in posts) if (_parentId(p) != null && !ids.contains(_parentId(p))) p];
}

/// 枠をたたむとき (D-913): これより多ければ、新しいほうの [dmBranchShown] 件だけ出して「前の n 件」で開く。
const dmBranchCollapseOver = 4;
const dmBranchShown = 3;

bool dmContinues(Post? prev, Post cur) {
  if (prev == null || prev.author.id != cur.author.id) return false;
  final gap = cur.createdAt.difference(prev.createdAt);
  if (gap.isNegative || gap > dmContinueWithin) return false;
  final parent = _parentId(cur);
  return parent == null || parent == prev.id;
}
