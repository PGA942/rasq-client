/// ML-KEM-768(FIPS 203)の**包む側だけ**(D-821)。運営あての個人情報の封筒(X-Wing、`xwing.dart`)に使う。
///
/// アプリは運営の公開鍵へ包むだけで、開かない(開くのは rasq-judge の運営者のブラウザ)ので、鍵の生成と decaps は持たない。
/// 整数は q = 3329 の範囲(積でも 2^24 未満)なので、Web(JS の数)でも同じに動く。SHA3 / SHAKE は pointycastle(MIT)。
/// 正しさは rasq-sdk-sample `rust/rasq-pii-seal/tests/vectors.json`(RustCrypto の ml-kem / x-wing)と突き合わせる
/// (`test/backend/staff_pii_test.dart`)。
library;

import 'dart:typed_data';

import 'package:pointycastle/digests/sha3.dart';
import 'package:pointycastle/digests/shake.dart';

const int _q = 3329;
const int _n = 256;
const int _k = 3;
const int _du = 10;
const int _dv = 4;

/// 公開鍵(encapsulation key)の長さ。
const int mlKem768PublicKeyLength = 384 * _k + 32;

/// 暗号文の長さ。
const int mlKem768CiphertextLength = 32 * (_du * _k + _dv);

class MlKemException implements Exception {
  const MlKemException(this.message);
  final String message;
  @override
  String toString() => 'MlKemException: $message';
}

Uint8List sha3_256(List<int> data) => _digest(SHA3Digest(256), data);
Uint8List sha3_512(List<int> data) => _digest(SHA3Digest(512), data);

Uint8List _digest(SHA3Digest d, List<int> data) {
  final input = Uint8List.fromList(data);
  d.update(input, 0, input.length);
  final out = Uint8List(d.digestSize);
  d.doFinal(out, 0);
  return out;
}

Uint8List _shake256(List<int> data, int length) {
  final d = SHAKEDigest(256);
  final input = Uint8List.fromList(data);
  d.update(input, 0, input.length);
  final out = Uint8List(length);
  d.doFinalRange(out, 0, length);
  return out;
}

/// 17 の BitRev7(i) 乗(NTT の回転因子)。
final List<int> _zetas = () {
  final z = List<int>.filled(128, 0);
  for (var i = 0; i < 128; i++) {
    z[i] = _pow(17, _bitRev7(i));
  }
  return z;
}();

/// 17 の 2·BitRev7(i)+1 乗(NTT の掛け算の γ)。
final List<int> _gammas = () {
  final g = List<int>.filled(128, 0);
  for (var i = 0; i < 128; i++) {
    g[i] = _pow(17, 2 * _bitRev7(i) + 1);
  }
  return g;
}();

int _bitRev7(int i) {
  var r = 0;
  for (var b = 0; b < 7; b++) {
    r |= ((i >> b) & 1) << (6 - b);
  }
  return r;
}

int _pow(int base, int e) {
  var r = 1;
  for (var i = 0; i < e; i++) {
    r = (r * base) % _q;
  }
  return r;
}

List<int> _ntt(List<int> f) {
  final a = List<int>.of(f);
  var k = 1;
  for (var len = 128; len >= 2; len >>= 1) {
    for (var start = 0; start < _n; start += 2 * len) {
      final zeta = _zetas[k++];
      for (var j = start; j < start + len; j++) {
        final t = (zeta * a[j + len]) % _q;
        a[j + len] = (a[j] - t + _q) % _q;
        a[j] = (a[j] + t) % _q;
      }
    }
  }
  return a;
}

List<int> _invNtt(List<int> f) {
  final a = List<int>.of(f);
  var k = 127;
  for (var len = 2; len <= 128; len <<= 1) {
    for (var start = 0; start < _n; start += 2 * len) {
      final zeta = _zetas[k--];
      for (var j = start; j < start + len; j++) {
        final t = a[j];
        a[j] = (t + a[j + len]) % _q;
        a[j + len] = (zeta * ((a[j + len] - t + _q) % _q)) % _q;
      }
    }
  }
  for (var i = 0; i < _n; i++) {
    a[i] = (a[i] * 3303) % _q;
  }
  return a;
}

List<int> _mulNtt(List<int> a, List<int> b) {
  final c = List<int>.filled(_n, 0);
  for (var i = 0; i < 128; i++) {
    final a0 = a[2 * i], a1 = a[2 * i + 1], b0 = b[2 * i], b1 = b[2 * i + 1];
    c[2 * i] = (a0 * b0 + ((a1 * b1) % _q) * _gammas[i]) % _q;
    c[2 * i + 1] = (a0 * b1 + a1 * b0) % _q;
  }
  return c;
}

List<int> _add(List<int> a, List<int> b) => [for (var i = 0; i < _n; i++) (a[i] + b[i]) % _q];

/// SampleNTT: SHAKE128(ρ ‖ j ‖ i) から q 未満の値を 256 個。
List<int> _sampleNtt(List<int> rho, int j, int i) {
  final xof = SHAKEDigest(128);
  final seed = Uint8List.fromList([...rho, j, i]);
  xof.update(seed, 0, seed.length);
  final out = <int>[];
  final buf = Uint8List(168);
  while (out.length < _n) {
    xof.doOutput(buf, 0, buf.length);
    for (var p = 0; p + 2 < buf.length && out.length < _n; p += 3) {
      final d1 = buf[p] | ((buf[p + 1] & 0x0f) << 8);
      final d2 = (buf[p + 1] >> 4) | (buf[p + 2] << 4);
      if (d1 < _q) out.add(d1);
      if (d2 < _q && out.length < _n) out.add(d2);
    }
  }
  return out;
}

/// SamplePolyCBD(η = 2)。
List<int> _cbd2(List<int> bytes) {
  final f = List<int>.filled(_n, 0);
  int bit(int i) => (bytes[i >> 3] >> (i & 7)) & 1;
  for (var i = 0; i < _n; i++) {
    final x = bit(4 * i) + bit(4 * i + 1);
    final y = bit(4 * i + 2) + bit(4 * i + 3);
    f[i] = (x - y + _q) % _q;
  }
  return f;
}

List<int> _prf2(List<int> r, int nonce) => _shake256([...r, nonce], 128);

int _compress(int x, int d) => (((x << (d + 1)) + _q) ~/ (2 * _q)) & ((1 << d) - 1);

void _encode(List<int> f, int d, Uint8List out, int offset) {
  var acc = 0, bits = 0, o = offset;
  for (final a in f) {
    acc |= a << bits;
    bits += d;
    while (bits >= 8) {
      out[o++] = acc & 0xff;
      acc >>= 8;
      bits -= 8;
    }
  }
}

List<int> _decode12(List<int> bytes, int offset) {
  final f = List<int>.filled(_n, 0);
  for (var i = 0; i < _n ~/ 2; i++) {
    final b0 = bytes[offset + 3 * i], b1 = bytes[offset + 3 * i + 1], b2 = bytes[offset + 3 * i + 2];
    f[2 * i] = b0 | ((b1 & 0x0f) << 8);
    f[2 * i + 1] = (b1 >> 4) | (b2 << 4);
  }
  return f;
}

/// ML-KEM-768.Encaps_internal(ek, m)。`m` は 32 バイトの乱数(テストベクタのために外から渡せる)。
/// 返すのは (共有の秘密 32 バイト, 暗号文 1088 バイト)。公開鍵の係数が q 以上なら [MlKemException](FIPS 203 の入力検査)。
(Uint8List, Uint8List) mlKem768Encapsulate(List<int> ek, List<int> m) {
  if (ek.length != mlKem768PublicKeyLength) throw const MlKemException('bad encapsulation key length');
  if (m.length != 32) throw const MlKemException('m must be 32 bytes');
  final tHat = [for (var i = 0; i < _k; i++) _decode12(ek, 384 * i)];
  for (final t in tHat) {
    if (t.any((c) => c >= _q)) throw const MlKemException('encapsulation key is not reduced mod q');
  }
  final rho = ek.sublist(384 * _k);
  final g = sha3_512([...m, ...sha3_256(ek)]);
  final key = Uint8List.fromList(g.sublist(0, 32));
  final r = g.sublist(32);

  var nonce = 0;
  final y = [for (var i = 0; i < _k; i++) _cbd2(_prf2(r, nonce++))];
  final e1 = [for (var i = 0; i < _k; i++) _cbd2(_prf2(r, nonce++))];
  final e2 = _cbd2(_prf2(r, nonce++));
  final yHat = [for (final p in y) _ntt(p)];

  // u = NTT⁻¹(Âᵀ ∘ ŷ) + e1。Â[i][j] = SampleNTT(ρ ‖ j ‖ i) なので、Âᵀ[i][j] = Â[j][i] = SampleNTT(ρ ‖ i ‖ j)。
  final u = <List<int>>[];
  for (var i = 0; i < _k; i++) {
    var acc = List<int>.filled(_n, 0);
    for (var j = 0; j < _k; j++) {
      acc = _add(acc, _mulNtt(_sampleNtt(rho, i, j), yHat[j]));
    }
    u.add(_add(_invNtt(acc), e1[i]));
  }
  var vAcc = List<int>.filled(_n, 0);
  for (var i = 0; i < _k; i++) {
    vAcc = _add(vAcc, _mulNtt(tHat[i], yHat[i]));
  }
  final mu = [for (var i = 0; i < _n; i++) ((m[i >> 3] >> (i & 7)) & 1) * 1665];
  final v = _add(_add(_invNtt(vAcc), e2), mu);

  final c = Uint8List(mlKem768CiphertextLength);
  for (var i = 0; i < _k; i++) {
    _encode([for (final x in u[i]) _compress(x, _du)], _du, c, 32 * _du * i);
  }
  _encode([for (final x in v) _compress(x, _dv)], _dv, c, 32 * _du * _k);
  return (key, c);
}
