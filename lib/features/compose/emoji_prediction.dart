import 'dart:math' as math;

import 'package:rasq_models/rasq_models.dart';

/// 絵文字予測 (D-040)。絵文字予測.md の初期統合スコアの**縮退版** —
/// SigLIP(意味検索)/ GLiNER(エンティティ共起)の配線前は、実装順 1〜4 の
/// ルールベース 3 系統だけで動かす:
///
/// score = 0.4 × name/alias の語句一致(BM25 の代用)
///       + 0.3 × 自分の利用履歴
///       + 0.2 × 既に付いているリアクション(強くしすぎない — 原文どおり低め)
///       + 0.1 × 最近使った
///
/// SigLIP/GLiNER が MlGateway 経由で使えるようになったら、この関数の前段に
/// 候補 50 件の意味検索と共起表の再順位付けを足す(表示は近傍検索+再順位のみ)。
List<String> predictEmojis({
  required String context,
  Map<String, int> existingReactions = const {},
  Map<String, int> history = const {},
  List<String> recent = const [],
  List<EmojiInfo> custom = const [],
  int? max = 8,
}) {
  final text = context.toLowerCase();

  String normalize(String r) {
    // リアクション形式 `:name@.:` → 挿入形式 `:name:`。
    if (!r.startsWith(':') || r.length < 2) return r;
    final name = r.substring(1, r.length - 1).split('@').first;
    return ':$name:';
  }

  // 同じ絵文字の書き方の違い(`:name@.:` / `:name:`)は 1 つにまとめて数える(2026-11-26: 前は書き方ごとに点数を足していて、
  // 同じ絵文字が二重に強くなっていた)。
  Map<String, int> merged(Map<String, int> m) {
    final out = <String, int>{};
    for (final e in m.entries) {
      out.update(normalize(e.key), (v) => v + e.value, ifAbsent: () => e.value);
    }
    return out;
  }

  // 回数は対数でならす(よく使う 1 つが、ほかや文脈の一致を大きく引き離さないように。2026-11-26)。
  Map<String, double> damped(Map<String, int> m) {
    if (m.isEmpty) return const {};
    final top = m.values.fold<int>(1, (a, b) => a > b ? a : b);
    final denom = math.log(1 + top);
    return {for (final e in m.entries) if (e.value > 0) e.key: math.log(1 + e.value) / denom};
  }

  final historyScore = damped(merged(history));
  final existingScore = damped(merged(existingReactions));

  final scores = <String, double>{};
  void add(String emoji, double score) {
    if (score <= 0) return;
    scores[emoji] = (scores[emoji] ?? 0) + score;
  }

  // 語句一致: カスタム絵文字の name / alias が文脈に現れる(2 文字以上)。
  for (final e in custom) {
    var match = 0.0;
    for (final key in [e.name, ...e.aliases]) {
      final k = key.toLowerCase();
      if (k.length >= 2 && text.contains(k)) {
        match = k.length >= 4 ? 1.0 : 0.7; // 長い一致ほど強い
        break;
      }
    }
    if (match > 0) add(':${e.name}:', 0.4 * match);
  }
  // 履歴・既存リアクション・最近。
  for (final e in historyScore.entries) {
    add(e.key, 0.3 * e.value);
  }
  for (final e in existingScore.entries) {
    add(e.key, 0.2 * e.value);
  }
  final seenRecent = <String>{};
  for (var i = 0; i < recent.length; i++) {
    final r = normalize(recent[i]);
    if (!seenRecent.add(r)) continue; // 最近の並びに同じものが何度あっても 1 回だけ
    add(r, 0.1 * (1.0 - i / (recent.length + 1)));
  }

  final ranked = scores.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  return [for (final e in (max == null ? ranked : ranked.take(max))) e.key];
}
