import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/rasq_links.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/app/share_in.dart';
import 'package:rasq_client/features/child_safe/child_gate.dart';
import 'package:rasq_client/features/child_safe/child_safe_providers.dart';

// D-698: ほかのアプリからの共有。
void main() {
  test('iOS の拡張のリンク: rasq://share#text=… を文字に。空や壊れた形は無し', () {
    final s = sharedInFromLink(Uri.parse('rasq://share#text=${Uri.encodeComponent('見て\nhttps://example.test/a?b=1&c=2')}'))!;
    expect(s.text, '見て\nhttps://example.test/a?b=1&c=2');
    expect(s.files, isEmpty);
    expect(sharedInFromLink(Uri.parse('rasq://share#text=')), isNull);
    expect(sharedInFromLink(Uri.parse('rasq://share#text=%E3')), isNull);
    expect(sharedInFromLink(Uri.parse('rasq://open#text=a')), isNull);
    expect(sharedInFromLink(Uri.parse('rasq://share#text=${'a' * 9000}'))!.text!.length, 8000);
  });

  test('Android のチャンネルの形', () {
    final s = SharedIn.fromMap({
      'text': 'hi',
      'files': [
        {'path': '/c/share_in/0_a.png', 'mimeType': 'image/png', 'name': 'a.png'},
        {'mimeType': 'image/png'},
      ],
    })!;
    expect(s.text, 'hi');
    expect(s.files.single.name, 'a.png');
    expect(SharedIn.fromMap({'text': '  ', 'files': const []}), isNull);
    expect(SharedIn.fromMap('x'), isNull);
  });

  test('受け箱: 聞き始める前のものは待たせ、リンクは共有のものだけ受ける', () async {
    final box = ShareInInbox();
    expect(box.deliverLink(Uri.parse('rasq://account/a')), isFalse);
    expect(box.deliverLink(Uri.parse('rasq://share#text=a')), isTrue);
    expect(box.listen().single.text, 'a');
    final got = <SharedIn>[];
    box.stream.listen(got.add);
    box.deliver(const SharedIn(text: 'b'));
    await Future<void>.delayed(Duration.zero);
    expect(got.single.text, 'b');
  });

  test('ルーター: 起動のもとになった共有のリンクはホームへ(コンポーザーはその上に)', () {
    expect(rasqDeepLinkLocation(Uri.parse('rasq://share#text=a')), Routes.home);
  });

  test('開けないとき: 保護者が決めるまで / ログインしていない', () {
    expect(shareInBlockedReason(loggedIn: true, gate: ChildGate.off), isNull);
    expect(shareInBlockedReason(loggedIn: false, gate: ChildGate.off), isNotNull);
    expect(shareInBlockedReason(loggedIn: true, gate: ChildGate(state: const ChildSafeState(managed: true, state: 'pending_setup'))), isNotNull);
  });
}
