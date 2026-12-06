// 運営あての個人情報の封筒の包む側 (D-821)。rasq-sdk-sample rust/rasq-pii-seal(RustCrypto の ml-kem / x-wing)と JS(noble)が
// 作ったテストベクタ(test/fixtures/staff_pii/vectors.json、SDK の写し)と、1 バイトも違わない封筒になること。
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/backend/staff_pii/ml_kem768.dart';
import 'package:rasq_client/backend/staff_pii/staff_pii_seal.dart';

Uint8List _hex(String h) => Uint8List.fromList([for (var i = 0; i < h.length; i += 2) int.parse(h.substring(i, i + 2), radix: 16)]);

void main() {
  final v = jsonDecode(File('test/fixtures/staff_pii/vectors.json').readAsStringSync()) as Map<String, dynamic>;
  final pk = base64.decode(v['publicKeyB64'] as String);
  final env = (v['envelope'] as Map).cast<String, Object?>();
  final signed = (v['signedKeyList'] as Map).cast<String, Object?>();
  final root = base64.decode(v['rootPublicKeyB64'] as String);

  test('kid と info が Rust と同じ', () {
    expect(piiKidOf(pk), v['kid']);
    expect(utf8.decode(piiInfo(v['purpose'] as String, v['kid'] as String)), v['info']);
    expect(piiPad(utf8.encode('{"contact":"pii@example.com"}')), base64.decode(v['plaintextB64'] as String));
  });

  test('決まった乱数で包むと Rust / JS と同じ封筒になる', () async {
    final got = await piiSealWithRandomness(pk, v['purpose'] as String, base64.decode(v['plaintextB64'] as String), _hex(v['randomnessHex'] as String));
    expect(got['enc'], env['enc']);
    expect(got['ct'], env['ct']);
    expect(got, env);
  });

  test('包むたびに違い、形は {v, kid, enc, ct} だけ・詰め物で長さが揃う', () async {
    final a = await piiSealJson(pk, PiiPurpose.profilePrivate, {'birthday': '04-01', 'location': '大阪'});
    final b = await piiSealJson(pk, PiiPurpose.profilePrivate, {'birthday': '04-01', 'location': '大阪'});
    expect(a.keys.toSet(), {'v', 'kid', 'enc', 'ct'});
    expect(a['enc'], isNot(b['enc']));
    expect(base64.decode(a['enc'] as String).length, xWingCiphertextLength);
    expect(base64.decode(a['ct'] as String).length, 256 + 16);
    final c = await piiSealJson(pk, PiiPurpose.reportContact, {'contact': 'x'});
    expect(base64.decode(c['ct'] as String).length, 256 + 16, reason: '短い連絡先でも長さから推し量れない');
    // 平文がそのまま載っていない
    expect(jsonEncode(a), isNot(contains('大阪')));
  });

  test('知らない purpose・長すぎる平文・壊れた公開鍵は包まない', () async {
    expect(() => piiSealJson(pk, 'other', {}), throwsA(isA<PiiSealException>()));
    expect(() => piiSealJson(pk, PiiPurpose.reportContact, {'contact': 'x' * piiMaxPlaintext}), throwsA(isA<PiiSealException>()));
    expect(() => piiSealJson(pk.sublist(1), PiiPurpose.reportContact, {}), throwsA(isA<PiiSealException>()));
    // ML-KEM の公開鍵の係数が q 以上(FIPS 203 の入力検査)
    final bad = Uint8List.fromList(pk)..[0] = 0xff..[1] = 0xff;
    expect(() => piiSealJson(bad, PiiPurpose.reportContact, {}), throwsA(isA<MlKemException>()));
  });

  test('鍵の一覧: 焼き込んだ署名の鍵で確かめる', () async {
    final list = await verifyStaffPiiKeyList(signed, [root]);
    expect(list.seq, 1);
    expect(list.current, v['kid']);
    expect(list.currentPublicKey, pk);
  });

  test('鍵の一覧: すり替え・知らない署名の鍵・巻き戻し・形違いを断る', () async {
    // doc の書き換え(運営の鍵のすり替え)
    final evilDoc = (signed['doc'] as String).replaceFirst('"seq":1', '"seq":7');
    await expectLater(verifyStaffPiiKeyList({...signed, 'doc': evilDoc}, [root]), throwsA(isA<PiiSealException>()));
    // 署名の 1 ビット
    final sig = base64.decode(signed['sig'] as String)..[0] ^= 1;
    await expectLater(verifyStaffPiiKeyList({...signed, 'sig': base64.encode(sig)}, [root]), throwsA(isA<PiiSealException>()));
    // 知らない署名の鍵(Central の設定だけを替えた偽の一覧)
    final other = await (await Ed25519().newKeyPairFromSeed(List.filled(32, 0x0e))).extractPublicKey();
    await expectLater(verifyStaffPiiKeyList(signed, [other.bytes]), throwsA(isA<PiiSealException>()));
    // 前に seq 2 を見ていれば、seq 1 の一覧には戻らない
    await expectLater(verifyStaffPiiKeyList(signed, [root], minSeq: 2), throwsA(isA<PiiSealException>()));
    // 欄の足し引き
    await expectLater(verifyStaffPiiKeyList({...signed, 'extra': 'x'}, [root]), throwsA(isA<PiiSealException>()));
    await expectLater(verifyStaffPiiKeyList({'doc': signed['doc']}, [root]), throwsA(isA<PiiSealException>()));
  });
}
