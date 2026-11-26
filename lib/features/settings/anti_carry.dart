import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_models/rasq_models.dart';

import 'settings_dsl.dart';

/// **AntiCarryMode** (D-711、ユーザー指定 2026-11-26)。
///
/// Misskey の大きなサーバーに特有の文化(与謝野晶子・レターパックの定型の大喜利など)と、初心者を持ち上げる bot に
/// 流されない(carry されない)ためのプロファイル。
///
/// - **載っているサーバーだけ**([antiCarryServers]、設定のページに出す): そのサーバーのアカウントで取った投稿にだけ効く。
/// - **段階**: 強 = 文化の定型 + bot の投稿とリノートを全部 / 中 = 文化の定型 + 初心者を持ち上げる bot / 弱 = 初心者を持ち上げる bot
///   だけ / オフ。
/// - **段階的に弱くする**(既定で入): 選んだ段階から、[AntiCarry.stepDays] 日ごとに 1 段ずつ弱くなり、最後はオフ
///   (慣れてきたら、少しずつ文化にも触れられるように)。
/// - 外した投稿は、ブロックしたワード (D-615) と同じく、TL・検索・通知から外す([BlockedWordMatcher] が使う)。
const antiCarryArea = 'anticarry';

/// AntiCarryMode が効くサーバー(この文化が多いところ)。
const antiCarryServers = <String>['misskey.io', 'nijimiss.moe', 'misskey.niri.la'];

/// 文化の定型(正規表現)。与謝野晶子の歌の大喜利・「レターパックで現金送れは全て詐欺です」の定型と、その略称。
final antiCarryMemePatterns = <RegExp>[
  RegExp(r'与謝野'),
  RegExp(r'レタ(?:ー)?パ(?:ック)?'),
  RegExp(r'送れは全て詐欺'),
  RegExp(r'は全て詐欺です'),
];

/// 初心者を持ち上げる bot(名前か @ハンドル)。
final antiCarryBeginnerBot = RegExp(r'初心者|新規さん|beginner|newbie|welcome', caseSensitive: false);

@immutable
class AntiCarry {
  const AntiCarry({this.level = 0, this.servers = antiCarryServers});

  /// 段階(0 = オフ / 1 = 弱 / 2 = 中 / 3 = 強)。段階的に弱くしたあとの値。
  final int level;
  final List<String> servers;

  static const off = AntiCarry();

  /// 段階的に弱くする間隔(日)の既定。
  static const stepDays = 7;

  bool get isOff => level <= 0;

  bool appliesTo(AccountId account) => !isOff && servers.contains(account.instance.toLowerCase());

  /// 選んだ段階 [chosen] を [since] から [stepEvery] 日ごとに 1 段ずつ弱くした今の段階。
  static int effectiveLevel(int chosen, {DateTime? since, bool weaken = true, int stepEvery = stepDays, DateTime? now}) {
    if (chosen <= 0) return 0;
    if (!weaken || since == null || stepEvery <= 0) return chosen.clamp(0, 3);
    final days = (now ?? DateTime.now()).difference(since).inDays;
    return (chosen - days ~/ stepEvery).clamp(0, 3);
  }

  static bool _beginnerBot(UserSummary u) => u.isBot && (antiCarryBeginnerBot.hasMatch(u.displayName) || antiCarryBeginnerBot.hasMatch(u.handle));

  static bool _meme(String? text) => text != null && text.isNotEmpty && antiCarryMemePatterns.any((r) => r.hasMatch(text));

  /// この投稿を外すか(載っているサーバーのアカウントで取ったものだけ)。
  bool blocks(Post p) {
    if (!appliesTo(p.account)) return false;
    final by = p.repostedBy;
    // 弱: 初心者を持ち上げる bot の投稿とリノート。
    if (_beginnerBot(p.author) || (by != null && _beginnerBot(by))) return true;
    if (level >= 2 && (_meme(p.body) || _meme(p.contentWarning) || (p.quote != null && _meme(p.quote!.body)))) return true;
    if (level >= 3 && (p.author.isBot || (by != null && by.isBot))) return true;
    return false;
  }
}

/// いまの AntiCarryMode(段階的に弱くしたあと)。
final antiCarryProvider = Provider<AntiCarry>((ref) {
  final v = ref.watch(settingsAreaProvider(antiCarryArea)).value ?? const <String, Object?>{};
  final chosen = int.tryParse('${v['level'] ?? 0}') ?? 0;
  final weaken = v['weaken'] != false;
  final stepEvery = int.tryParse('${v['stepDays'] ?? AntiCarry.stepDays}') ?? AntiCarry.stepDays;
  final since = DateTime.tryParse('${v['since'] ?? ''}');
  // 段階を選び直したら、そこから数え直す(選んだ段階を覚えておき、違えば今から)。
  if (chosen > 0 && (since == null || '${v['sinceLevel']}' != '$chosen')) {
    scheduleMicrotask(() async {
      final store = ref.read(settingsAreaProvider(antiCarryArea).notifier);
      await store.set('since', DateTime.now().toUtc().toIso8601String());
      await store.set('sinceLevel', '$chosen');
    });
    return AntiCarry(level: chosen);
  }
  return AntiCarry(level: AntiCarry.effectiveLevel(chosen, since: since, weaken: weaken, stepEvery: stepEvery));
});
