import 'dart:io' as io;
import 'dart:typed_data';

import 'package:archive/archive.dart' show Inflate, InputMemoryStream, OutputMemoryStream;
import 'package:flutter/foundation.dart' show kIsWeb;

/// 画像ライブラリへ渡す前の関所 (D-643、Codex Security 2026-11-22)。
///
/// `package:image` の `startDecode` は「寸法を読むだけ」ではない: OpenEXR は画素の置き場を、JPEG は係数のブロックを、
/// 寸法を返す前に確保する。PNG は展開した量を寸法と照らさず、JPEG の EXIF は輪になった目次を読み続ける。なので、
///
/// - 受けるのは、ヘッダーだけで寸法が分かる **PNG・JPEG・GIF・WebP** の 4 つ。形式はライブラリに当てさせない。
/// - 寸法はここでバイト列から読む。通ったものは、**復号に要る部分だけに組み直して**渡す(ライブラリとこことで
///   読み方が食い違っても、別の寸法や余計な節に届かないように)。動くものは先頭のフレームだけ。
enum GatedFormat { png, jpeg, gif, webp }

/// [bytes] が [maxWidth] × [maxHeight] に収まる 4 形式のどれかなら、渡してよいバイト列。それ以外は null。
({GatedFormat format, Uint8List bytes})? gateImage(Uint8List bytes, {required int maxWidth, required int maxHeight}) {
  bool fits(int w, int h) => w > 0 && h > 0 && w <= maxWidth && h <= maxHeight;
  if (_has(bytes, 0, _pngSignature)) {
    final out = _png(bytes, fits);
    return out == null ? null : (format: GatedFormat.png, bytes: out);
  }
  if (_has(bytes, 0, const [0xFF, 0xD8, 0xFF])) {
    final out = _jpeg(bytes, fits);
    return out == null ? null : (format: GatedFormat.jpeg, bytes: out);
  }
  if (_hasText(bytes, 0, 'GIF87a') || _hasText(bytes, 0, 'GIF89a')) {
    // 画面の寸法は決まった位置にある。フレームがそれに収まることは、ライブラリが確保の前に見る。
    if (bytes.length < 13) return null;
    final d = ByteData.sublistView(bytes);
    if (!fits(d.getUint16(6, Endian.little), d.getUint16(8, Endian.little))) return null;
    return (format: GatedFormat.gif, bytes: bytes);
  }
  if (_hasText(bytes, 0, 'RIFF') && _hasText(bytes, 8, 'WEBP')) {
    final out = _webp(bytes, fits);
    return out == null ? null : (format: GatedFormat.webp, bytes: out);
  }
  return null;
}

typedef _Fits = bool Function(int width, int height);

const _pngSignature = [137, 80, 78, 71, 13, 10, 26, 10];

bool _has(Uint8List b, int at, List<int> want) {
  if (at < 0 || at + want.length > b.length) return false;
  for (var i = 0; i < want.length; i++) {
    if (b[at + i] != want[i]) return false;
  }
  return true;
}

bool _hasText(Uint8List b, int at, String want) => _has(b, at, want.codeUnits);

// ── PNG ──

/// IHDR(先頭に 1 つ)と、絵に要る節だけに組み直す。IDAT は寸法から決まる量までしか展開されないことも確かめる。
Uint8List? _png(Uint8List b, _Fits fits) {
  final d = ByteData.sublistView(b);
  if (b.length < 33 || d.getUint32(8) != 13 || !_hasText(b, 12, 'IHDR')) return null;
  final w = d.getUint32(16), h = d.getUint32(20);
  if (!fits(w, h)) return null;
  final bits = b[24], colour = b[25], interlace = b[28];
  final channels = switch (colour) { 0 => 1, 2 => 3, 3 => 1, 4 => 2, 6 => 4, _ => 0 };
  if (channels == 0 || !const [1, 2, 4, 8, 16].contains(bits) || interlace > 1) return null;

  final out = BytesBuilder()..add(Uint8List.sublistView(b, 0, 33));
  final idat = <Uint8List>[];
  var at = 33;
  while (at + 12 <= b.length) {
    final n = d.getUint32(at);
    final end = at + 12 + n;
    if (end > b.length) return null;
    final type = String.fromCharCodes(b, at + 4, at + 8);
    if (type == 'IHDR') return null; // 2 つ目の寸法
    if (type == 'IEND') break;
    final keep = switch (type) {
      'IDAT' => true,
      'PLTE' => n <= 768,
      'tRNS' => n <= 256,
      'gAMA' => n == 4,
      _ => false,
    };
    if (keep) out.add(Uint8List.sublistView(b, at, end));
    if (type == 'IDAT') idat.add(Uint8List.sublistView(b, at + 8, at + 8 + n));
    at = end;
  }
  if (idat.isEmpty || !_inflatesWithin(idat, _pngRawSize(w, h, bits * channels, interlace == 1) + 1024)) return null;
  out.add(const [0, 0, 0, 0, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82]);
  return out.toBytes();
}

/// 展開した IDAT の大きさ(行ごとの 1 バイト + 画素)。
int _pngRawSize(int w, int h, int bitsPerPixel, bool adam7) {
  int pass(int pw, int ph) => pw == 0 || ph == 0 ? 0 : ph * (1 + (pw * bitsPerPixel + 7) ~/ 8);
  if (!adam7) return pass(w, h);
  return pass((w + 7) ~/ 8, (h + 7) ~/ 8) +
      pass((w + 3) ~/ 8, (h + 7) ~/ 8) +
      pass((w + 3) ~/ 4, (h + 3) ~/ 8) +
      pass((w + 1) ~/ 4, (h + 3) ~/ 4) +
      pass((w + 1) ~/ 2, (h + 1) ~/ 4) +
      pass(w ~/ 2, (h + 1) ~/ 2) +
      pass(w, h ~/ 2);
}

class _TooLarge implements Exception {
  const _TooLarge();
}

/// 展開しながら量だけを数え、[limit] を超えた時点でやめる。
bool _inflatesWithin(List<Uint8List> parts, int limit) {
  try {
    if (kIsWeb) {
      // dart:io の zlib が無い。ライブラリは zlib を続けて何本でも展開するので、1 本ちょうどのものだけ受ける。
      final joined = BytesBuilder();
      parts.forEach(joined.add);
      final all = joined.toBytes();
      if (all.length < 6) return false;
      final input = InputMemoryStream(Uint8List.sublistView(all, 2));
      Inflate.stream(input, output: _LimitedOutput(limit));
      return input.position + 4 >= all.length - 2;
    }
    final sink = io.zlib.decoder.startChunkedConversion(_CountingSink(limit));
    const step = 4096;
    for (final p in parts) {
      for (var i = 0; i < p.length; i += step) {
        sink.add(Uint8List.sublistView(p, i, i + step < p.length ? i + step : p.length));
      }
    }
    sink.close();
    return true;
  } catch (_) {
    return false; // 大きすぎる / 壊れている
  }
}

class _CountingSink implements Sink<List<int>> {
  _CountingSink(this.limit);
  final int limit;
  var _seen = 0;

  @override
  void add(List<int> data) {
    _seen += data.length;
    if (_seen > limit) throw const _TooLarge();
  }

  @override
  void close() {}
}

class _LimitedOutput extends OutputMemoryStream {
  _LimitedOutput(this.limit);
  final int limit;

  void _room(int n) {
    if (length + n > limit) throw const _TooLarge();
  }

  @override
  void writeByte(int value) {
    _room(1);
    super.writeByte(value);
  }

  @override
  void writeBytes(List<int> bytes, {int? length}) {
    _room(length ?? bytes.length);
    super.writeBytes(bytes, length: length);
  }

  @override
  void writeBackReference(int distance, int count) {
    _room(count);
    super.writeBackReference(distance, count);
  }
}

// ── JPEG ──

const _sof = [0xC0, 0xC1, 0xC2];
const _dht = 0xC4, _eoi = 0xD9, _sos = 0xDA, _dqt = 0xDB, _dri = 0xDD, _app1 = 0xE1, _app14 = 0xEE, _com = 0xFE;

/// 1 つの画像を走査する回数の上限(プログレッシブでもふつうは 10 前後)。
const _maxScans = 100;

bool _isApp(int marker) => marker >= 0xE0 && marker <= 0xEF;

/// SOF・表・走査だけに組み直す。EXIF は向きの 1 項目だけを作り直す。
Uint8List? _jpeg(Uint8List b, _Fits fits) {
  final d = ByteData.sublistView(b);
  final body = BytesBuilder();
  int? orientation;
  var hasFrame = false, scans = 0;
  var at = 2;
  while (at < b.length) {
    // 次の印(FF の詰め物と、印の前の余計なバイトは読み飛ばす)。
    while (at < b.length && b[at] != 0xFF) {
      at++;
    }
    while (at < b.length && b[at] == 0xFF) {
      at++;
    }
    if (at >= b.length) break;
    final marker = b[at++];
    if (marker == 0) continue;
    if (marker == _eoi) break;
    if (at + 2 > b.length) break;
    final n = d.getUint16(at);
    final end = at + n;
    if (n < 2 || end > b.length) return null;
    final segment = Uint8List.sublistView(b, at + 2, end);

    var keep = false;
    if (_sof.contains(marker)) {
      if (hasFrame || !_frameFits(segment, fits)) return null;
      hasFrame = keep = true;
    } else if (marker == _dht || marker == _dqt || marker == _dri) {
      // 走査の後の表に APP の印が隠れていると、読み位置のずれたライブラリがそれを EXIF として読む。
      if (scans > 0 && _hidesAppMarker(segment)) return null;
      keep = true;
    } else if (marker == _sos) {
      if (!hasFrame || ++scans > _maxScans) return null;
      keep = true;
    } else if (marker == _app14) {
      keep = segment.length >= 12 && _hasText(segment, 0, 'Adobe'); // CMYK / YCCK の見分けに要る
    } else if (marker == _app1) {
      orientation ??= _exifOrientation(segment);
    } else if (!_isApp(marker) && marker != _com) {
      return null; // 読めない形式の枠(算術符号・可逆・階層)や、ここに来てはいけない印
    }
    if (keep) {
      body
        ..add([0xFF, marker])
        ..add(Uint8List.sublistView(b, at, end));
    }
    at = end;

    if (marker == _sos) {
      // 圧縮された中身 = 次の印まで(FF 00 と RST は中身のうち)。
      var i = at;
      while (i < b.length) {
        if (b[i] == 0xFF && i + 1 < b.length) {
          final next = b[i + 1];
          if (next != 0 && !(next >= 0xD0 && next <= 0xD7)) break;
        }
        i++;
      }
      body.add(Uint8List.sublistView(b, at, i));
      at = i;
    }
  }
  if (scans == 0) return null;
  final out = BytesBuilder()..add(const [0xFF, 0xD8]);
  if (orientation != null && orientation > 1) {
    out.add([
      0xFF, _app1, 0, 0x22, 0x45, 0x78, 0x69, 0x66, 0, 0, // 長さ・"Exif"
      0x4D, 0x4D, 0, 42, 0, 0, 0, 8, // TIFF の頭
      0, 1, 0x01, 0x12, 0, 3, 0, 0, 0, 1, 0, orientation, 0, 0, // 項目は向きだけ
      0, 0, 0, 0, // 次の目次は無い
    ]);
  }
  out
    ..add(body.toBytes())
    ..add(const [0xFF, _eoi]);
  return out.toBytes();
}

bool _frameFits(Uint8List s, _Fits fits) {
  if (s.length < 6) return false;
  final d = ByteData.sublistView(s);
  final components = s[5];
  if (components < 1 || components > 4 || s.length != 6 + 3 * components) return false;
  if (!fits(d.getUint16(3), d.getUint16(1))) return false;
  // 標本化の倍率も確保の量に掛かる。規格どおり 1〜4 だけ。
  for (var i = 0; i < components; i++) {
    final hv = s[7 + 3 * i];
    final h = hv >> 4, v = hv & 15;
    if (h < 1 || h > 4 || v < 1 || v > 4) return false;
  }
  return true;
}

bool _hidesAppMarker(Uint8List s) {
  for (var i = 0; i + 1 < s.length; i++) {
    if (s[i] == 0xFF && _isApp(s[i + 1])) return true;
  }
  return false;
}

/// EXIF の最初の目次にある向き(1〜8)。ほかの項目・次の目次は読まない。
int? _exifOrientation(Uint8List s) {
  if (s.length < 16 || !_has(s, 0, const [0x45, 0x78, 0x69, 0x66, 0, 0])) return null;
  final Endian e;
  if (_hasText(s, 6, 'II')) {
    e = Endian.little;
  } else if (_hasText(s, 6, 'MM')) {
    e = Endian.big;
  } else {
    return null;
  }
  final d = ByteData.sublistView(s);
  if (d.getUint16(8, e) != 42) return null;
  final ifd = 6 + d.getUint32(10, e);
  if (ifd + 2 > s.length) return null;
  final count = d.getUint16(ifd, e);
  for (var i = 0, p = ifd + 2; i < count && p + 12 <= s.length; i++, p += 12) {
    if (d.getUint16(p, e) != 0x0112) continue;
    if (d.getUint16(p + 2, e) != 3) return null;
    final v = d.getUint16(p + 8, e);
    return v >= 1 && v <= 8 ? v : null;
  }
  return null;
}

// ── WebP ──

/// 先頭の絵の `VP8 ` / `VP8L`(と透明の `ALPH`)だけの静止画に組み直す。寸法は絵そのものの頭から読む。
Uint8List? _webp(Uint8List b, _Fits fits) {
  final d = ByteData.sublistView(b);
  Uint8List? alpha, picture;
  var lossless = false;

  // 節を順に見る。動くもの (`ANMF`) は最初のフレームの中へ 1 段だけ入る。
  bool scan(int from, int to, {required bool inFrame}) {
    var at = from;
    while (at + 8 <= to) {
      final n = d.getUint32(at + 4, Endian.little);
      final start = at + 8;
      if (start + n > to) return false;
      switch (String.fromCharCodes(b, at, at + 4)) {
        case 'ALPH':
          alpha ??= Uint8List.sublistView(b, start, start + n);
        case 'VP8 ' || 'VP8L':
          lossless = b[at + 3] == 0x4C;
          picture = Uint8List.sublistView(b, start, start + n);
          return true;
        case 'ANMF':
          if (inFrame || n < 16) return false;
          return scan(start + 16, start + n, inFrame: true);
      }
      at = start + n + (n & 1);
    }
    return false;
  }

  if (!scan(12, b.length, inFrame: false)) return null;
  final p = picture!;
  if (p.length < 10) return null;
  final pd = ByteData.sublistView(p);
  if (lossless) {
    if (p[0] != 0x2F) return null;
    final v = pd.getUint32(1, Endian.little);
    if (!fits((v & 0x3FFF) + 1, ((v >> 14) & 0x3FFF) + 1)) return null;
  } else {
    if (!_has(p, 3, const [0x9D, 0x01, 0x2A])) return null;
    // ライブラリは拡大の 2 ビットも含めた 16 ビットで確保するので、同じ読み方で比べる。
    if (!fits(pd.getUint16(6, Endian.little), pd.getUint16(8, Endian.little))) return null;
  }

  final body = BytesBuilder();
  void chunk(String type, Uint8List data) {
    body
      ..add(type.codeUnits)
      ..add((ByteData(4)..setUint32(0, data.length, Endian.little)).buffer.asUint8List())
      ..add(data);
    if (data.length.isOdd) body.addByte(0);
  }

  final a = alpha;
  if (!lossless && a != null) chunk('ALPH', a);
  chunk(lossless ? 'VP8L' : 'VP8 ', p);
  final content = body.toBytes();
  return (BytesBuilder()
        ..add('RIFF'.codeUnits)
        ..add((ByteData(4)..setUint32(0, content.length + 4, Endian.little)).buffer.asUint8List())
        ..add('WEBP'.codeUnits)
        ..add(content))
      .toBytes();
}
