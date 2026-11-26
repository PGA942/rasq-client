/// Achievements are owned by the SNS account, including their original unlock time.
class SnsAchievement {
  const SnsAchievement(this.id, this.unlockedAt);
  final String id;
  final DateTime? unlockedAt;
}

class AccountAchievements {
  const AccountAchievements(this.items, {this.notesCount});
  final List<SnsAchievement> items;
  final int? notesCount;

  factory AccountAchievements.fromWire(Map<String, Object?> value) {
    final rows = value['items'];
    if (rows is! List) throw const FormatException('Expected achievement list');
    final items = <String, SnsAchievement>{};
    for (final row in rows.whereType<Map>()) {
      final id = row['name'];
      if (id is! String || id.isEmpty) continue;
      final time = row['unlockedAt'];
      final at = switch (time) {
        int ms when ms >= 0 && ms <= 8640000000000000 =>
          DateTime.fromMillisecondsSinceEpoch(ms),
        String s => DateTime.tryParse(s)?.toLocal(),
        _ => null,
      };
      items[id] = SnsAchievement(id, at);
    }
    final sorted = items.values.toList()
      ..sort(
        (a, b) => (b.unlockedAt?.millisecondsSinceEpoch ?? -1).compareTo(
          a.unlockedAt?.millisecondsSinceEpoch ?? -1,
        ),
      );
    return AccountAchievements(
      sorted,
      notesCount: value['notesCount'] is int
          ? value['notesCount'] as int
          : null,
    );
  }
}
