import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/session/session_providers.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_client/text/inline_spans.dart';
import 'package:rasq_design/rasq_design.dart' show RasqEmojiSpan;
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

// D-703: 描くときに足りないサーバーの絵文字を問い合わせる・見つからなかったものもあとで取り直す。
void main() {
  test('描いたときに表に無い絵文字を問い合わせ、届いたら表に入る', () async {
    final session = FakeSnsSession(fakeSession(), const [], localEmojis: {'kamo'});
    final c = ProviderContainer(overrides: [
      sessionStorageProvider.overrideWithValue(MemorySessionStorage()),
      currentSnsSessionProvider.overrideWithValue(session),
    ]);
    addTearDown(c.dispose);
    expect(c.read(emojiCacheProvider), isEmpty);
    InlineSpans.parse('あと :kamo: と :nope: と :kamo@.:', emojis: c.read(emojiCacheProvider));
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    final m = c.read(emojiCacheProvider);
    expect(m['kamo'], Uri.parse('https://example.test/emoji/kamo.png'));
    expect(m.containsKey('nope'), isTrue);
    expect(m['nope'], isNull);
  });

  test('捨てた入れ物の知らせ先は外す', () {
    final c = ProviderContainer(overrides: [
      sessionStorageProvider.overrideWithValue(MemorySessionStorage()),
      currentSnsSessionProvider.overrideWithValue(FakeSnsSession(fakeSession(), const [])),
    ]);
    c.read(emojiCacheProvider);
    expect(InlineSpans.onMissingEmoji, isNotNull);
    c.dispose();
    expect(InlineSpans.onMissingEmoji, isNull);
  });

  test('アカウントごとの表 (D-706): その表から足りない絵文字は、そのアカウントのサーバーへ', () async {
    final other = AccountSession(account: const AccountId(kind: SnsKind.misskey, instance: 'misskey.io', handle: 'xepos'), pluginId: 'p', token: 't', createdAt: DateTime(2026));
    final current = FakeSnsSession(fakeSession(), const [], localEmojis: {'mine'});
    final io = FakeSnsSession(other, const [], localEmojis: {'ki_kyuji'});
    final c = ProviderContainer(overrides: [
      sessionStorageProvider.overrideWithValue(MemorySessionStorage()),
      currentSnsSessionProvider.overrideWithValue(current),
      sessionForAccountProvider(other.account.key).overrideWithValue(io),
    ]);
    addTearDown(c.dispose);
    c.read(emojiCacheProvider);
    final table = c.read(accountEmojiCacheProvider(other.account.key));
    InlineSpans.parse(':ki_kyuji: :mine:', emojis: table);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(c.read(accountEmojiCacheProvider(other.account.key))['ki_kyuji'], Uri.parse('https://example.test/emoji/ki_kyuji.png'));
    expect(c.read(emojiCacheProvider).containsKey('ki_kyuji'), isFalse, reason: 'いまのアカウントには問い合わせない');
  });

  test('投稿の絵文字を重ねた表も、もとの表の持ち主へ', () async {
    final session = FakeSnsSession(fakeSession(), const [], localEmojis: {'kamo'});
    final c = ProviderContainer(overrides: [
      sessionStorageProvider.overrideWithValue(MemorySessionStorage()),
      currentSnsSessionProvider.overrideWithValue(session),
    ]);
    addTearDown(c.dispose);
    final base = c.read(emojiCacheProvider);
    final merged = withEmojiOwner({...base, 'remote': Uri.parse('https://r.test/r.png')}, base);
    final spans = InlineSpans.parse(':remote: :kamo:', emojis: merged);
    expect(spans.whereType<RasqEmojiSpan>().first.url.toString(), 'https://r.test/r.png');
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(c.read(emojiCacheProvider)['kamo'], isNotNull);
  });
}
