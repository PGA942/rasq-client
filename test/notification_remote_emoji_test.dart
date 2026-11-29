import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/notifications/notifications_screen.dart';
import 'package:rasq_models/rasq_models.dart';

// D-761: 通知に来たほかのサーバーの絵文字は、URL が無ければ受けた Misskey のサーバーの /emoji/ で引く。
void main() {
  const mk = AccountId(kind: SnsKind.misskey, instance: 'misskey.example', handle: 'me');
  const md = AccountId(kind: SnsKind.mastodon, instance: 'mastodon.example', handle: 'me');

  test('Misskey 系: name@host → /emoji/name@host.webp、name@. → /emoji/name.webp', () {
    expect(remoteEmojiFallbackUrl('blobcat@other.example', mk), Uri.parse('https://misskey.example/emoji/blobcat@other.example.webp'));
    expect(remoteEmojiFallbackUrl('blobcat@.', mk), Uri.parse('https://misskey.example/emoji/blobcat.webp'));
  });

  test('Misskey 系でない・サーバーの付かない名前は出さない', () {
    expect(remoteEmojiFallbackUrl('blobcat@other.example', md), isNull);
    expect(remoteEmojiFallbackUrl('blobcat', mk), isNull);
    expect(remoteEmojiFallbackUrl('blobcat@other.example', null), isNull);
  });
}
