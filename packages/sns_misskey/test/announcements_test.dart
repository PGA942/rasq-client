import 'package:sns_misskey/src/misskey_session.dart';
import 'package:test/test.dart';

void main() {
  test('announcements: 既読・画像(相対は自サーバー)を読み、形の違う行と危ない画像は落とす', () {
    final list = misskeyAnnouncements([
      {'id': 'a', 'title': '題', 'text': '本文', 'imageUrl': '/files/x.png', 'createdAt': '2026-11-22T00:00:00.000Z', 'isRead': true},
      {'id': 'b', 'title': 'x', 'imageUrl': 'javascript:alert(1)'},
      {'title': 'id が無い'},
      {'id': 'c', 'title': 3, 'text': null, 'imageUrl': 'http://[broken'},
    ], host: 'mk.test');
    expect([for (final a in list) a.id], ['a', 'b', 'c']);
    expect(list[0].read, isTrue);
    expect(list[0].imageUrl, Uri.parse('https://mk.test/files/x.png'));
    expect(list[1].imageUrl, isNull);
    expect(list[2].title, '');
  });
}
