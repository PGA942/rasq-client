/// 運営あての非公開の個人情報の封筒 rasq-pii/v1 の**包む側**(D-821)。仕様は rasq-sdk-sample `docs/STAFF_PII.md`。
///
/// - X-Wing(draft-06: ML-KEM-768 + X25519)で共有の秘密を作り、HKDF-SHA-256 で AES-256-GCM の鍵と nonce を出す。
///   `info` = `"rasq-pii/v1\n" ‖ purpose ‖ "\n" ‖ kid` を HKDF の info と AES-GCM の AAD の両方に。
/// - 封筒 `{"v":1,"kid","enc","ct"}`(標準の base64)。平文は JSON の後ろに空白を足して 256 バイトの倍数。
/// - 運営の公開鍵の一覧 `{doc, sig, signer}` を、アプリに焼き込んだ署名の鍵(Ed25519)で確かめる(配信元を乗っ取られても
///   鍵をすり替えられない)。`seq` が前に受け入れたもの以上であることも見る(古い一覧への巻き戻し)。
///
/// 開く側(秘密鍵)はアプリに無い。X25519 / HKDF / AES-GCM / Ed25519 は package:cryptography(Apache-2.0)、
/// SHA3 は pointycastle(MIT)。
library;

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as hashes;
import 'package:cryptography/cryptography.dart';

import 'ml_kem768.dart';

const int piiEnvelopeVersion = 1;
const String piiKeyAlg = 'X-Wing-06';
const String piiKeyListKind = 'rasq-staff-pii-keys';
const int xWingPublicKeyLength = 1216;
const int xWingCiphertextLength = 1120;
const int piiMaxPlaintext = 16 * 1024;
const int piiPadBlock = 256;

/// 決まっている purpose(Central S-149 が受け取る口)。
abstract final class PiiPurpose {
  static const developerFiling = 'developer-filing';
  static const commerceSeller = 'commerce-seller';
  static const profilePrivate = 'profile-private';
  static const reportContact = 'report-contact';
  static const appealContact = 'appeal-contact';
  static const all = [developerFiling, commerceSeller, profilePrivate, reportContact, appealContact];
}

class PiiSealException implements Exception {
  const PiiSealException(this.message);
  final String message;
  @override
  String toString() => 'PiiSealException: $message';
}

/// SHA-256 の先頭 8 バイトの小文字 16 進。X-Wing の公開鍵の kid と、署名の鍵の signer。
String piiKidOf(List<int> publicKey) =>
    hashes.sha256.convert(publicKey).bytes.sublist(0, 8).map((b) => b.toRadixString(16).padLeft(2, '0')).join();

Uint8List piiInfo(String purpose, String kid) => Uint8List.fromList(utf8.encode('rasq-pii/v1\n$purpose\n$kid'));

/// JSON の後ろに空白を足して 256 バイトの倍数に。
Uint8List piiPad(List<int> json) {
  final n = max(1, (json.length + piiPadBlock - 1) ~/ piiPadBlock) * piiPadBlock;
  final out = Uint8List(n)..fillRange(0, n, 0x20);
  out.setRange(0, json.length, json);
  return out;
}

const _xWingLabel = [0x5c, 0x2e, 0x2f, 0x2f, 0x5e, 0x5c]; // \.//^\

/// X-Wing の Encaps(draft-06)。`randomness` は 64 バイト(前の 32 が ML-KEM、後ろの 32 が X25519)。
/// 返すのは (共有の秘密 32 バイト, enc 1120 バイト)。
Future<(Uint8List, Uint8List)> xWingEncapsulate(List<int> publicKey, List<int> randomness) async {
  if (publicKey.length != xWingPublicKeyLength) throw const PiiSealException('bad public key length');
  if (randomness.length != 64) throw const PiiSealException('randomness must be 64 bytes');
  final pkM = publicKey.sublist(0, mlKem768PublicKeyLength);
  final pkX = publicKey.sublist(mlKem768PublicKeyLength);
  final (ssM, ctM) = mlKem768Encapsulate(pkM, randomness.sublist(0, 32));
  final x25519 = X25519();
  final ek = await x25519.newKeyPairFromSeed(randomness.sublist(32));
  final ctX = (await ek.extractPublicKey()).bytes;
  final ssX = await (await x25519.sharedSecretKey(keyPair: ek, remotePublicKey: SimplePublicKey(pkX, type: KeyPairType.x25519))).extractBytes();
  final ss = sha3_256([...ssM, ...ssX, ...ctX, ...pkX, ..._xWingLabel]);
  return (ss, Uint8List.fromList([...ctM, ...ctX]));
}

/// 決まった乱数で包む(テストベクタ用)。`plaintext` は詰め物を済ませたもの。
Future<Map<String, Object>> piiSealWithRandomness(List<int> publicKey, String purpose, List<int> plaintext, List<int> randomness) async {
  if (!PiiPurpose.all.contains(purpose)) throw const PiiSealException('unknown purpose');
  if (plaintext.length > piiMaxPlaintext) throw const PiiSealException('plaintext too large');
  final kid = piiKidOf(publicKey);
  final (ss, enc) = await xWingEncapsulate(publicKey, randomness);
  final info = piiInfo(purpose, kid);
  final okm = await (Hkdf(hmac: Hmac.sha256(), outputLength: 44)).deriveKey(secretKey: SecretKey(ss), nonce: const <int>[], info: info);
  final bytes = await okm.extractBytes();
  final box = await AesGcm.with256bits().encrypt(plaintext, secretKey: SecretKey(bytes.sublist(0, 32)), nonce: bytes.sublist(32, 44), aad: info);
  return {
    'v': piiEnvelopeVersion,
    'kid': kid,
    'enc': base64.encode(enc),
    'ct': base64.encode([...box.cipherText, ...box.mac.bytes]),
  };
}

/// JSON のオブジェクトを詰め物つきで包み、封筒(JSON のオブジェクト)を返す。
Future<Map<String, Object>> piiSealJson(List<int> publicKey, String purpose, Map<String, Object?> plaintext, {Random? random}) {
  final rng = random ?? Random.secure();
  final randomness = List<int>.generate(64, (_) => rng.nextInt(256));
  return piiSealWithRandomness(publicKey, purpose, piiPad(utf8.encode(jsonEncode(plaintext))), randomness);
}

/// 確かめた運営の公開鍵の一覧。
class StaffPiiKeyList {
  const StaffPiiKeyList({required this.seq, required this.current, required this.currentPublicKey});
  final int seq;
  final String current;
  final Uint8List currentPublicKey;
}

/// 一覧 `{doc, sig, signer}` を確かめる。`roots` は焼き込んだ署名の鍵(Ed25519 の 32 バイト)。`minSeq` より古い一覧は断る。
Future<StaffPiiKeyList> verifyStaffPiiKeyList(Map<String, Object?> signed, List<List<int>> roots, {int minSeq = 0}) async {
  Never fail(String m) => throw PiiSealException('bad key list: $m');
  if (signed.keys.toSet().difference({'doc', 'sig', 'signer'}).isNotEmpty || signed.length != 3) fail('shape');
  final doc = signed['doc'], sig = signed['sig'], signer = signed['signer'];
  if (doc is! String || sig is! String || signer is! String) fail('shape');
  final root = roots.where((r) => r.length == 32 && piiKidOf(r) == signer).firstOrNull;
  if (root == null) fail('unknown signer');
  final message = [...utf8.encode('rasq-staff-pii-keys/v1\n'), ...utf8.encode(doc)];
  final List<int> sigBytes;
  try {
    sigBytes = base64.decode(sig);
  } on FormatException {
    fail('signature');
  }
  final ok = sigBytes.length == 64 &&
      await Ed25519().verify(message, signature: Signature(sigBytes, publicKey: SimplePublicKey(root, type: KeyPairType.ed25519)));
  if (!ok) fail('signature');

  final Object? list;
  try {
    list = jsonDecode(doc);
  } on FormatException {
    fail('json');
  }
  if (list is! Map<String, Object?>) fail('json');
  if (list['v'] != 1 || list['kind'] != piiKeyListKind) fail('kind');
  final seq = list['seq'];
  if (seq is! int || seq < 1) fail('seq');
  if (seq < minSeq) fail('older than the one already seen');
  final current = list['current'];
  final keys = list['keys'];
  if (current is! String || keys is! List) fail('keys');
  for (final k in keys) {
    if (k is! Map || k['kid'] != current) continue;
    if (k['status'] != 'active' || k['alg'] != piiKeyAlg || k['pk'] is! String) fail('current');
    final pk = base64.decode(k['pk'] as String);
    if (pk.length != xWingPublicKeyLength || piiKidOf(pk) != current) fail('current');
    return StaffPiiKeyList(seq: seq, current: current, currentPublicKey: pk);
  }
  fail('current');
}
