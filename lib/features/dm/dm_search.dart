import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_models/rasq_models.dart';

import '../search/search_filter.dart';

/// DM の検索 (D-610): 並び替え・期間は検索のページと同じチップ(状態は DM だけのもの)。
final dmFilterProvider = NotifierProvider<SearchFilterStore, SearchFilterState>(SearchFilterStore.new);

/// DM の並び替え(リアクションは無いので、関連順 / 新しい順 / 古い順)。
const dmSortOptions = [SearchSort.relevance, SearchSort.newest, SearchSort.oldest];

/// ルームを [query](相手の名前 / @ハンドル / ルームの名前 / 最後のメッセージ、大文字小文字は見ない)と [filter] で絞って並べる。
/// - 関連順: 名前やハンドルに当たったルームを先に、メッセージにだけ当たったルームを後に(それぞれは元の並び = 新しい順)。
/// - 新しい順 / 古い順: 最後のメッセージの時刻(メッセージの無いルームは後ろ)。
/// - 期間: 最後のメッセージがその期間に入るルームだけ。
List<DmRoom> filterDmRooms(List<DmRoom> rooms, String query, SearchFilterState filter, {DateTime? now}) {
  final q = query.trim().toLowerCase();
  final window = filter.period.window;
  final cutoff = window == null ? null : (now ?? DateTime.now()).subtract(window);
  bool nameHit(DmRoom r) => r.displayTitle.toLowerCase().contains(q) || r.peer.displayName.toLowerCase().contains(q) || r.peer.handle.toLowerCase().contains(q);
  bool bodyHit(DmRoom r) => (r.lastPost?.body ?? '').toLowerCase().contains(q);
  final hits = [
    for (final r in rooms)
      if ((q.isEmpty || nameHit(r) || bodyHit(r)) && (cutoff == null || (r.lastPost?.createdAt.isAfter(cutoff) ?? false))) r,
  ];
  int byTime(DmRoom a, DmRoom b) {
    final x = a.lastPost?.createdAt, y = b.lastPost?.createdAt;
    if (x == null || y == null) return x == null ? (y == null ? 0 : 1) : -1;
    return y.compareTo(x);
  }

  switch (filter.sort) {
    case SearchSort.relevance || SearchSort.reactions:
      if (q.isEmpty) return hits;
      return [
        for (final r in hits)
          if (nameHit(r)) r,
        for (final r in hits)
          if (!nameHit(r)) r,
      ];
    case SearchSort.newest:
      return [...hits]..sort(byTime);
    case SearchSort.oldest:
      final withTime = [
        for (final r in hits)
          if (r.lastPost != null) r,
      ]..sort((a, b) => byTime(b, a));
      return [
        ...withTime,
        for (final r in hits)
          if (r.lastPost == null) r,
      ];
  }
}
