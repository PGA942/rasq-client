import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/session/session_providers.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_client/text/inline_spans.dart';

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
}
