import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/post/post_detail_screen.dart';
import 'package:rasq_models/rasq_models.dart';

// D-723: 投稿の詳細で切り替えたアカウントは画面の外に置く(カラムを移って作り直されても切り替えたまま)。
void main() {
  const a = AccountId(kind: SnsKind.misskey, instance: 'mi.example', handle: 'me');
  const b = AccountId(kind: SnsKind.misskey, instance: 'misskey.io', handle: 'me');
  Post post(String id, AccountId acc) => Post(id: id, account: acc, author: UserSummary(id: 'u', account: acc, displayName: 'u'), createdAt: DateTime(2026), body: 'x');

  test('切り替えを覚え、元に戻すと消える。100 件まで', () {
    final c = ProviderContainer.test();
    final original = post('1', a);
    c.read(postAccountSwitchProvider.notifier).set(original.key, post('9', b));
    expect(c.read(postAccountSwitchProvider)[original.key]?.account, b);
    c.read(postAccountSwitchProvider.notifier).set(original.key, null);
    expect(c.read(postAccountSwitchProvider), isEmpty);
    for (var i = 0; i < 120; i++) {
      c.read(postAccountSwitchProvider.notifier).set('k$i', post('$i', b));
    }
    expect(c.read(postAccountSwitchProvider).length, 100);
    expect(c.read(postAccountSwitchProvider).containsKey('k119'), isTrue);
  });
}
