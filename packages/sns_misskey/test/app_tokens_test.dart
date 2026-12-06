import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';
import 'package:sns_misskey/src/misskey_session.dart';
import 'package:test/test.dart';

// 連携アプリ / アクセストークン (D-852)。
void main() {
  const me = AccountId(kind: SnsKind.misskey, instance: 'mk.test', handle: 'me');

  MisskeySession session(Future<http.Response> Function(String path, Map<String, Object?> body) handler, {String token = 'T'}) => MisskeySession(
        AccountSession(account: me, pluginId: 'p', token: token, createdAt: DateTime(2026)),
        client: MockClient((req) async => handler(req.url.path.replaceFirst('/api/', ''), (jsonDecode(req.body) as Map).cast<String, Object?>())),
      );

  http.Response json(Object? body, [int status = 200]) => http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});
  http.Response error(int status, String code) => json({'error': {'message': code, 'code': code, 'id': 'x'}}, status);

  test('i/apps を読めるサーバーでは一覧する(名前・時刻・権限)', () async {
    final s = session((path, body) async {
      expect(path, 'i/apps');
      expect(body['i'], 'T');
      return json([
        {'id': 't1', 'name': 'RASQ', 'createdAt': '2026-12-01T00:00:00.000Z', 'lastUsedAt': '2026-12-05T00:00:00.000Z', 'permission': ['read:account', 'write:notes']},
        {'id': 't2', 'name': null, 'createdAt': '2026-11-01T00:00:00.000Z', 'permission': []},
      ]);
    });
    final list = await s.appTokens();
    expect([for (final t in list) t.id], ['t1', 't2']);
    expect(list[0].fromRasq, isTrue);
    expect(list[0].permissions, ['read:account', 'write:notes']);
    expect(list[0].lastUsedAt, DateTime.utc(2026, 12, 5));
    expect(list[1].name, isNull);
    expect(list[1].fromRasq, isFalse);
  });

  test('本家(secure の口)で断られたら UnsupportedError(ホストは SNS の設定へ案内する)', () async {
    final s = session((path, body) async => error(403, 'ACCESS_DENIED'));
    await expectLater(s.appTokens(), throwsA(isA<UnsupportedError>()));
    await expectLater(s.revokeAppToken('t1'), throwsA(isA<UnsupportedError>()));
    final s400 = session((path, body) async => error(400, 'PERMISSION_DENIED'));
    await expectLater(s400.revokeAppToken('t1'), throwsA(isA<UnsupportedError>()));
  });

  test('ほかの失敗(サーバーの不調)は UnsupportedError にしない', () async {
    final s = session((path, body) async => error(500, 'INTERNAL_ERROR'));
    await expectLater(s.appTokens(), throwsA(isA<SnsApiException>()));
  });

  test('id での失効は tokenId を送る', () async {
    final seen = <Map<String, Object?>>[];
    final s = session((path, body) async {
      expect(path, 'i/revoke-token');
      seen.add(body);
      return http.Response('', 204);
    });
    await s.revokeAppToken('t9');
    expect(seen.single['tokenId'], 't9');
    expect(seen.single.containsKey('token'), isFalse);
  });

  test('自分の鍵の失効は token = いまの鍵。もう通らない鍵(401)は失効済みとみなす', () async {
    final seen = <Map<String, Object?>>[];
    final s = session((path, body) async {
      seen.add(body);
      return http.Response('', 204);
    }, token: 'SECRET');
    await s.revokeOwnToken();
    expect(seen.single['token'], 'SECRET');

    final gone = session((path, body) async => error(401, 'AUTHENTICATION_FAILED'));
    await gone.revokeOwnToken();

    final old = session((path, body) async => error(403, 'ACCESS_DENIED'));
    await expectLater(old.revokeOwnToken(), throwsA(isA<UnsupportedError>()));

    final empty = session((path, body) async => http.Response('', 204), token: '');
    await expectLater(empty.revokeOwnToken(), throwsA(isA<UnsupportedError>()));
  });

  test('SNS の設定の案内先', () {
    expect(snsAppSettingsUrl(me), Uri.parse('https://mk.test/settings/apps'));
    expect(snsAppSettingsUrl(const AccountId(kind: SnsKind.mastodon, instance: 'md.test', handle: 'a')), Uri.parse('https://md.test/oauth/authorized_applications'));
    expect(snsAppSettingsUrl(const AccountId(kind: SnsKind.bluesky, instance: 'bsky.social', handle: 'a')), Uri.parse('https://bsky.app/settings/app-passwords'));
    expect(snsAppSettingsUrl(const AccountId(kind: SnsKind.other, instance: 'x.test', handle: 'a')), isNull);
  });
}
