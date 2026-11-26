import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/settings/anti_carry.dart';
import 'package:rasq_client/features/settings/blocked_words.dart';
import 'package:rasq_models/rasq_models.dart';

// D-711: AntiCarryMode。
void main() {
  const io = AccountId(kind: SnsKind.misskey, instance: 'misskey.io', handle: 'me');
  const other = AccountId(kind: SnsKind.misskey, instance: 'mi.example', handle: 'me');
  UserSummary u(String id, {bool bot = false, String? name}) => UserSummary(id: id, account: AccountId(kind: SnsKind.misskey, instance: 'misskey.io', handle: id), displayName: name ?? id, isBot: bot);
  Post p(String body, {AccountId account = io, UserSummary? author, UserSummary? by}) =>
      Post(id: body.hashCode.toString(), account: account, author: author ?? u('a'), createdAt: DateTime(2026), body: body, repostedBy: by);

  final beginnerBot = u('shoshinsha_bot', bot: true, name: '初心者優遇bot');
  final otherBot = u('weather', bot: true, name: '天気bot');

  test('段階: 弱 = 初心者を持ち上げる bot / 中 = + 文化の定型 / 強 = + bot すべて', () {
    const weak = AntiCarry(level: 1), medium = AntiCarry(level: 2), strong = AntiCarry(level: 3);
    final meme = p('その気持ち、与謝野晶子なら');
    final letter = p('レターパックで現金送れは全て詐欺です');
    final boosted = p('はじめました', by: beginnerBot);
    final botPost = p('今日は晴れ', author: otherBot);
    final plain = p('ふつうの投稿');
    expect([meme, letter, boosted, botPost, plain].map(weak.blocks), [false, false, true, false, false]);
    expect([meme, letter, boosted, botPost, plain].map(medium.blocks), [true, true, true, false, false]);
    expect([meme, letter, boosted, botPost, plain].map(strong.blocks), [true, true, true, true, false]);
    expect(AntiCarry.off.blocks(boosted), isFalse);
  });

  test('載っているサーバーのアカウントで取った投稿だけ', () {
    expect(const AntiCarry(level: 3).blocks(p('与謝野', account: other)), isFalse);
    expect(const AntiCarry(level: 3).blocks(p('与謝野')), isTrue);
  });

  test('段階的に弱くする: 間隔ごとに 1 段、最後はオフ。切っていれば弱くしない', () {
    final since = DateTime(2026, 11, 1);
    expect(AntiCarry.effectiveLevel(3, since: since, now: DateTime(2026, 11, 5)), 3);
    expect(AntiCarry.effectiveLevel(3, since: since, now: DateTime(2026, 11, 8)), 2);
    expect(AntiCarry.effectiveLevel(3, since: since, now: DateTime(2026, 11, 22)), 0);
    expect(AntiCarry.effectiveLevel(3, since: since, stepEvery: 3, now: DateTime(2026, 11, 4)), 2);
    expect(AntiCarry.effectiveLevel(3, since: since, weaken: false, now: DateTime(2027)), 3);
  });

  test('ブロックしたワードの絞り込みに入る(語が無くても効く)', () {
    final m = BlockedWordMatcher(const [], antiCarry: const AntiCarry(level: 2));
    expect(m.isEmpty, isFalse);
    expect(m.filter([p('与謝野'), p('ふつう')]).map((x) => x.body), ['ふつう']);
    expect(BlockedWordMatcher(const []).isEmpty, isTrue);
  });
}
