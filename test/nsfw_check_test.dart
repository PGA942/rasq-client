import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/settings/nsfw_check.dart';
import 'package:rasq_client/features/settings/safety.dart';
import 'package:rasq_models/rasq_models.dart';

class _Fake extends NsfwClassifier {
  _Fake(this.scores);
  final Map<String, double> scores;
  final asked = <Uri>[];
  @override
  bool get available => true;
  @override
  Future<double?> score(Uri image) async {
    asked.add(image);
    return scores['$image'];
  }
}

// D-697: 画像の自動の閲覧注意。
void main() {
  const account = AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'tester');
  MediaItem img(String n, {bool sensitive = false}) => MediaItem(id: n, type: MediaType.image, url: Uri.parse('https://example.test/$n.png'), sensitive: sensitive);
  Post post(List<MediaItem> media) => Post(id: 'p', account: account, author: const UserSummary(id: 'u', account: account, displayName: 'U'), createdAt: DateTime(2026), body: '', media: media);

  test('設定: 既定はオフ、しきい値は 3 段', () {
    expect(NsfwPrefs.of(const {}).enabled, isFalse);
    expect(NsfwPrefs.of(const {'threshold': 'strict'}).threshold, 0.85);
    expect(NsfwPrefs.of(const {'threshold': 'permissive'}).threshold, 0.5);
    expect(NsfwPrefs.of(const {}).threshold, 0.7);
  });

  test('しきい値以上の添付だけ閲覧注意に。印のあるものと判定済みは判定しない。オフなら何もしない', () async {
    final fake = _Fake({'https://example.test/a.png': 0.9, 'https://example.test/b.png': 0.2});
    final c = ProviderContainer(overrides: [nsfwClassifierProvider.overrideWithValue(fake), nsfwPrefsProvider.overrideWithValue(const NsfwPrefs(enabled: true))]);
    addTearDown(c.dispose);
    final p = post([img('a'), img('b'), img('c', sensitive: true)]);
    await c.read(nsfwVerdictsProvider.notifier).check(p);
    expect(c.read(nsfwVerdictsProvider), {'https://example.test/a.png'});
    expect(fake.asked.length, 2);
    await c.read(nsfwVerdictsProvider.notifier).check(p);
    expect(fake.asked.length, 2);

    final off = _Fake({});
    final c2 = ProviderContainer(overrides: [nsfwClassifierProvider.overrideWithValue(off), nsfwPrefsProvider.overrideWithValue(const NsfwPrefs())]);
    addTearDown(c2.dispose);
    await c2.read(nsfwVerdictsProvider.notifier).check(p);
    expect(off.asked, isEmpty);
  });

  test('判定器が入っていなければ何もしない', () async {
    final c = ProviderContainer(overrides: [nsfwPrefsProvider.overrideWithValue(const NsfwPrefs(enabled: true))]);
    addTearDown(c.dispose);
    await c.read(nsfwVerdictsProvider.notifier).check(post([img('a')]));
    expect(c.read(nsfwVerdictsProvider), isEmpty);
  });

  test('判定した添付は、表示の設定が show でもクッション、hide なら取り除く', () {
    final items = [img('a'), img('b')];
    const flagged = {'https://example.test/a.png'};
    final (blur, _) = const SafetySettings(flaggedMedia: flagged).applyTo(items);
    expect([for (final m in blur) m.sensitive], [true, false]);
    final (show, _) = const SafetySettings(sensitiveMedia: 'show', flaggedMedia: flagged).applyTo(items);
    expect([for (final m in show) m.sensitive], [true, false]);
    final (hide, map) = const SafetySettings(sensitiveMedia: 'hide', flaggedMedia: flagged).applyTo(items);
    expect(hide.single.id, 'b');
    expect(map, [1]);
  });
}
