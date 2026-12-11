import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/text/nyaize.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:sns_misskey/sns_misskey.dart';

/// Misskey の Cat (D-891) とアイコンフレーム (D-892)。
void main() {
  const host = 'misskey.test';
  const viewer = AccountId(kind: SnsKind.misskey, instance: host, handle: 'me');

  test('猫の話し方: 日本語と英語(Misskey の nyaize と同じ)', () {
    expect(nyaize('なにかな ナス ﾅﾝ'), 'にゃにかにゃ ニャス ﾆｬﾝ');
    expect(nyaize('banana Good morning everyone'), 'banyanya Good mornyan everynyan');
    expect(nyaize('NANA'), 'NYANYA');
    expect(nyaize('나는 고양이다'), '냐는 고양이다냥');
  });

  test('韓国語: ㄴ+ㅏ/ㅓ → ㅑ/ㅕ(パッチム付きも)、文末の終結語尾の後に 냥', () {
    expect(nyaize('나 너 난 날 남 넌'), '냐 녀 냔 냘 냠 년');
    expect(nyaize('좋아요. 먹어! 그렇지?'), '좋아요냥. 먹어냥! 그렇지냥?');
    expect(nyaize('밥을 먹다가 잤다.'), '밥을 먹다가 잤다냥.', reason: '文の途中の 다 には付けない');
  });

  test('中国語: 吗・妙・秒・庙・了 → 喵、。！？ の手前に 喵(かなの無い本文だけ)', () {
    expect(nyaize('你好吗？', chinese: true), '你好喵？', reason: '吗 が 喵 になれば重ねない');
    expect(nyaize('我吃饭了。太妙了！', chinese: true), '我吃饭喵。太喵喵！');
    expect(nyaize('等一秒钟', chinese: true), '等一喵钟');
    String zh(String t) => (nyaizeSpans([RasqTextSpan(t)]).single as RasqTextSpan).text;
    expect(zh('我很好。'), '我很好喵。', reason: '漢字だけの本文は中国語として');
    expect(zh('作業が終了しました。3秒です。'), '作業が終了しました。3秒です。', reason: 'かながあれば日本語(中国語のルールは当てない)');
  });

  test('本文の部品: 文字だけ変え、コード・リンク・メンションはそのまま', () {
    final out = nyaizeSpans([
      const RasqTextSpan('なに '),
      const RasqTextSpan('なに', code: true),
      RasqLinkSpan('なに', url: Uri.parse('https://example.test/na')),
      const RasqMentionSpan('nana'),
      const RasqTransformSpan('x2', children: [RasqTextSpan('なつ', bold: true)]),
    ]);
    expect((out[0] as RasqTextSpan).text, 'にゃに ');
    expect((out[1] as RasqTextSpan).text, 'なに');
    expect((out[2] as RasqLinkSpan).text, 'なに');
    expect((out[3] as RasqMentionSpan).handle, 'nana');
    final inner = (out[4] as RasqTransformSpan).children.single as RasqTextSpan;
    expect((inner.text, inner.bold), ('にゃつ', true));
  });

  test('Misskey の人: isCat とアイコンフレームを読み、wire を通しても残る', () {
    final u = MisskeyMappers.user({
      'id': 'u1',
      'username': 'neko',
      'isCat': true,
      'avatarDecorations': [
        {'id': 'd1', 'url': 'https://misskey.test/deco.png', 'angle': 0.1, 'flipH': true, 'offsetX': 0.9, 'offsetY': -0.05},
        {'id': 'bad', 'url': 'javascript:alert(1)'},
      ],
    }, account: viewer, host: host);
    expect(u.isCat, isTrue);
    expect(u.avatarDecorations, hasLength(1), reason: 'http(s) でない URL は捨てる');
    final d = u.avatarDecorations.single;
    expect((d.id, d.angle, d.flipH, d.offsetX, d.offsetY), ('d1', 0.1, true, 0.25, -0.05), reason: 'ずれは ±0.25 に収める');
    final back = SnsWire.userFrom(SnsWire.user(u));
    expect(back.isCat, isTrue);
    expect(back.avatarDecorations.single.url, d.url);
    // Misskey でない人の isCat は見ない。
    expect(SnsWire.userFrom({'id': 'x', 'kind': 'mastodon', 'handle': 'a', 'isCat': true}).isCat, isFalse);
  });

  testWidgets('アイコン: 猫耳とフレーム。見る側の設定で消せる', (tester) async {
    final u = UserSummary(
      id: 'u1',
      account: const AccountId(kind: SnsKind.misskey, instance: host, handle: 'neko'),
      displayName: 'ねこ',
      isCat: true,
      avatarDecorations: [AvatarDecoration(id: 'd1', url: Uri.parse('https://misskey.test/deco.png'))],
    );
    Widget app(bool cat, bool frames) => MaterialApp(home: Scaffold(body: Center(child: RasqAvatarExtrasScope(cat: cat, frames: frames, child: RasqUserAvatar(user: u, size: 48)))));
    await tester.pumpWidget(app(true, true));
    expect(find.byKey(const ValueKey('avatar.catEars')), findsOneWidget);
    expect(find.byKey(const ValueKey('avatar.decoration.0')), findsOneWidget);
    await tester.pumpWidget(app(false, false));
    expect(find.byKey(const ValueKey('avatar.catEars')), findsNothing);
    expect(find.byKey(const ValueKey('avatar.decoration.0')), findsNothing);
  });
}
