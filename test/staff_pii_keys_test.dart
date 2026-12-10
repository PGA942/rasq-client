// 運営の鍵の一覧の取得と seq の記憶 (D-822)、プロフィールの非公開欄 (D-823)、通報・異議申立ての連絡先 (D-824)。
// 一覧は SDK のテストベクタ(test/fixtures/staff_pii/vectors.json)の署名つきのもの、Central は MockClient。
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rasq_client/backend/orgate_client.dart';
import 'package:rasq_client/backend/staff_pii/private_profile.dart';
import 'package:rasq_client/backend/staff_pii/staff_pii_keys.dart';
import 'package:rasq_client/backend/staff_pii/staff_pii_seal.dart';
import 'package:rasq_client/session/session_storage.dart';

void main() {
  final v = jsonDecode(File('test/fixtures/staff_pii/vectors.json').readAsStringSync()) as Map<String, dynamic>;
  final signed = (v['signedKeyList'] as Map).cast<String, Object?>();
  final root = base64.decode(v['rootPublicKeyB64'] as String);
  final kid = v['kid'] as String;

  /// Central の代わり。`/staff-pii-keys` は一覧、ほかは [handler]。
  (OrgateClient, List<http.Request>) central({Map<String, Object?>? keyList, Future<http.Response> Function(http.Request r)? handler}) {
    final seen = <http.Request>[];
    final client = OrgateClient(
      baseUrl: Uri.parse('https://central.example'),
      httpClient: MockClient((r) async {
        seen.add(r);
        if (r.url.path.endsWith('/staff-pii-keys')) {
          return keyList == null
              ? http.Response(jsonEncode({'error': {'code': 'pii_keys_unavailable', 'message': 'no'}}), 404)
              : http.Response(jsonEncode(keyList), 200);
        }
        return handler == null ? http.Response('', 204) : handler(r);
      }),
    );
    return (client, seen);
  }

  group('焼き込む署名の鍵', () {
    test('dart-define の base64 を足し、32 バイトにならないものは捨てる', () {
      final b = base64.encode(root);
      expect(staffPiiRootKeys(define: '', builtIn: const []), isEmpty);
      expect(staffPiiRootKeys(define: '$b, xx ,${base64.encode([1, 2, 3])}', builtIn: const []), [root]);
    });

    test('本番の署名の鍵を焼き込んである (D-880)', () {
      final keys = staffPiiRootKeys(define: '');
      expect(keys, hasLength(staffPiiBuiltInRootKeys.length));
      expect(keys, isNotEmpty);
      for (final k in keys) {
        expect(k, hasLength(32));
      }
    });
  });

  group('StaffPiiSealer (D-822)', () {
    test('一覧を確かめて包み、受け入れた seq を接続先ごとに覚える', () async {
      final (client, _) = central(keyList: signed);
      final storage = MemorySessionStorage();
      final sealer = StaffPiiSealer(client: client, storage: storage, roots: [root]);
      final env = await sealer.seal(PiiPurpose.reportContact, {'contact': 'a@example.com'});
      expect(env['kid'], kid);
      expect(await storage.read('staffPii.seq.v1:https://central.example'), '1');
    });

    test('覚えた seq より古い一覧(巻き戻し)・知らない署名の鍵・署名の鍵が無いアプリは包まない', () async {
      final (client, _) = central(keyList: signed);
      final rolledBack = StaffPiiSealer(client: client, storage: MemorySessionStorage({'staffPii.seq.v1:https://central.example': '2'}), roots: [root]);
      await expectLater(rolledBack.keys(), throwsA(isA<StaffPiiUnavailableException>().having((e) => e.reason, 'reason', StaffPiiUnavailable.badKeyList)));

      final otherRoot = StaffPiiSealer(client: client, storage: MemorySessionStorage(), roots: [Uint8List(32)..fillRange(0, 32, 7)]);
      await expectLater(otherRoot.keys(), throwsA(isA<StaffPiiUnavailableException>().having((e) => e.reason, 'reason', StaffPiiUnavailable.badKeyList)));

      final noRoots = StaffPiiSealer(client: client, storage: MemorySessionStorage(), roots: const []);
      await expectLater(noRoots.keys(), throwsA(isA<StaffPiiUnavailableException>().having((e) => e.reason, 'reason', StaffPiiUnavailable.noRootKeys)));

      final tampered = {...signed, 'doc': (signed['doc'] as String).replaceFirst('"seq":1', '"seq":9')};
      final (client2, _) = central(keyList: tampered);
      final bad = StaffPiiSealer(client: client2, storage: MemorySessionStorage(), roots: [root]);
      await expectLater(bad.keys(), throwsA(isA<StaffPiiUnavailableException>()));
    });

    test('Central にまだ一覧が無ければ noKeyList', () async {
      final (client, _) = central();
      final sealer = StaffPiiSealer(client: client, storage: MemorySessionStorage(), roots: [root]);
      await expectLater(sealer.keys(), throwsA(isA<StaffPiiUnavailableException>().having((e) => e.reason, 'reason', StaffPiiUnavailable.noKeyList)));
    });

    test('409 pii_key_retired なら一覧を取り直して 1 度だけ包み直す', () async {
      var puts = 0;
      final (client, seen) = central(
        keyList: signed,
        handler: (r) async => ++puts == 1
            ? http.Response(jsonEncode({'error': {'code': 'pii_key_retired', 'message': 'retired'}}), 409)
            : http.Response(jsonEncode({'sealed': true}), 200),
      );
      final sealer = StaffPiiSealer(client: client, storage: MemorySessionStorage(), roots: [root]);
      final res = await sealer.sendSealed(PiiPurpose.profilePrivate, {'birthday': '04-01', 'location': ''}, (env) => client.putJson('/me/private-profile', {'envelope': env}));
      expect(res['sealed'], true);
      expect(puts, 2);
      expect(seen.where((r) => r.url.path.endsWith('/staff-pii-keys')).length, 2);
    });
  });

  group('通報・異議申立ての連絡先 (D-824)', () {
    test('空なら包まずに null、書いてあれば封筒(平文は送らない)', () async {
      final (client, _) = central(keyList: signed);
      final sealer = StaffPiiSealer(client: client, storage: MemorySessionStorage(), roots: [root]);
      expect(await sendWithOptionalContact(sealer, PiiPurpose.reportContact, '  ', (env) async => env), isNull);
      final env = await sendWithOptionalContact(sealer, PiiPurpose.reportContact, 'me@example.com', (env) async => env);
      expect(env!.keys.toSet(), {'v', 'kid', 'enc', 'ct'});
      expect(jsonEncode(env), isNot(contains('me@example.com')));
    });

    test('書いてあるのに包めなければ送らない', () async {
      var sent = false;
      await expectLater(
        sendWithOptionalContact(null, PiiPurpose.appealContact, 'me@example.com', (env) async => sent = true),
        throwsA(isA<StaffPiiUnavailableException>()),
      );
      expect(sent, isFalse);
    });
  });

  group('プロフィールの非公開欄 (D-823)', () {
    test('非公開の欄だけを包んで PUT /me/private-profile、無くしたら DELETE', () async {
      final (client, seen) = central(keyList: signed, handler: (r) async => http.Response(jsonEncode({'sealed': true}), 200));
      final sealer = StaffPiiSealer(client: client, storage: MemorySessionStorage(), roots: [root]);
      const draft = PrivateProfileDraft(birthday: '2000-04-01', location: '大阪', birthdayPrivate: true);
      expect(draft.sealedFields, {'birthday': '2000-04-01', 'location': ''});
      await syncPrivateProfile(client: client, sealer: sealer, next: draft, hadSealed: false);
      final put = seen.lastWhere((r) => r.method == 'PUT');
      expect(put.url.path, endsWith('/me/private-profile'));
      final body = jsonDecode(put.body) as Map<String, dynamic>;
      expect((body['envelope'] as Map).keys.toSet(), {'v', 'kid', 'enc', 'ct'});
      expect(put.body, isNot(contains('2000-04-01')));

      await syncPrivateProfile(client: client, sealer: sealer, next: const PrivateProfileDraft(), hadSealed: true);
      expect(seen.last.method, 'DELETE');
      final before = seen.length;
      await syncPrivateProfile(client: client, sealer: sealer, next: const PrivateProfileDraft(), hadSealed: false);
      expect(seen.length, before);
    });

    test('端末の控えはアカウントごと。非公開が無くなれば消す', () async {
      final storage = MemorySessionStorage();
      const draft = PrivateProfileDraft(birthday: '04-01', location: '大阪', locationPrivate: true);
      await draft.write(storage, 'acc-1');
      final back = await PrivateProfileDraft.read(storage, 'acc-1');
      expect(back!.locationPrivate, isTrue);
      expect(back.location, '大阪');
      expect(await PrivateProfileDraft.read(storage, 'acc-2'), isNull);
      await const PrivateProfileDraft().write(storage, 'acc-1');
      expect(await PrivateProfileDraft.read(storage, 'acc-1'), isNull);
    });

    test('誕生日の書式', () {
      expect(isValidPrivateBirthday(''), isTrue);
      expect(isValidPrivateBirthday('04-01'), isTrue);
      expect(isValidPrivateBirthday('2000-04-01'), isTrue);
      expect(isValidPrivateBirthday('4/1'), isFalse);
    });
  });
}
