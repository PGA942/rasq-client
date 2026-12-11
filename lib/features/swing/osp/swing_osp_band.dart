// Swing OSP の帯 (D-893)。舞台(1 枚目の画像)の**下に足す**記述の領域に、場面([SwingOspScene])のバイト列を書く / 読む。
//
// - 形: 書くときは舞台を幅 [ospBandWidth] = 1024px にし、その下に高さ 4px × 行数 の帯を足す。1 マス 4×4px の 256 列。
//   左の 2 列は行ごとの校正(暗・明)、右の [ospLabelCols] = 48 列(192px)は「📡Swing OSP」と書く所(読むときは見ない)、
//   間の 206 列がデータ(1 マス 1 ビット = 暗か明か。4px のマスは JPEG の 8×8 に割られるので、段を 4 つにすると崩れる)。
// - いちばん下の行は**足の行**: 印 'S' 'O'・版・行数・中身の長さ・ブロックの数 の 7 バイト + RS 訂正 8 バイト。
//   読む側は幅から倍率を出し、下から足の行を読んで帯の高さを知る。
// - その上の行が中身: 場面のバイト列を最大 200 バイトずつのブロックに分け、ブロックごとに RS(GF(2^8))訂正 24 バイト
//   (12 バイトまで直す)。ブロックをまたいでバイトを交互に並べ(1 行まるごと潰れても 1 ブロックに集まらない)、白色化する。
// - 色: 舞台の下端の平均の色相で、暗 = [iconThemeRamp] の 0 段、明 = 3 段。
// - 動画の舞台 (D-894): マスを 8×8px にする([OspCell.video]、128 列: 校正 2・文字 24・データ 102)。H.264 の 8×8 の変換の
//   ブロックに揃い、半分以下に縮めて再エンコードされても崩れにくい。読む側は 4px と 8px の両方を試す。
import 'dart:math' as math;
import 'dart:typed_data';

import '../../theme/icon_theme/icon_theme_codec.dart' show IconThemeRs, IconThemeRsError, iconThemeRamp, iconThemeWhiten;
import 'swing_osp_scene.dart';

const ospBandWidth = 1024;
const _calCols = 2;

/// マスの大きさ。
enum OspCell {
  /// 画像の舞台: 4×4px(256 列、データ 206)。
  image(4),

  /// 動画の舞台: 8×8px(128 列、データ 102)。
  video(8);

  const OspCell(this.px);
  final int px;
  int get cols => ospBandWidth ~/ px;

  /// 右の「📡Swing OSP」の列(192px)。
  int get labelCols => 192 ~/ px;
  int get dataCols => cols - labelCols - _calCols;
}

/// 画像のマスの一辺(既定)。
const ospCell = 4;
const ospCols = ospBandWidth ~/ ospCell; // 256
const ospLabelCols = 48;
const ospDataCols = ospCols - ospLabelCols - _calCols; // 206
const _footK = 7, _footNsym = 8;
const _blockK = 200, _blockNsym = 24;
const _magic0 = 0x53, _magic1 = 0x4F; // 'S' 'O'

/// 帯の行の上限(中身はおよそ 1.3KB まで)。
const ospMaxRows = 64;

/// 中身の長さ [len] のバイト列を書くのに要る行数(足の行を含む)。
int ospBandRows(int len, {OspCell cell = OspCell.image}) {
  final blocks = math.max(1, (len + _blockK - 1) ~/ _blockK);
  final bits = (len + blocks * _blockNsym) * 8;
  final need = (bits + cell.dataCols - 1) ~/ cell.dataCols + 1;
  // 足の行は 120 ビット(8px のマスでも 1 行に収まるよう、足りなければ 2 行にしない: 102 列なので 2 行に分ける)。
  return need + (cell.dataCols < (_footK + _footNsym) * 8 ? 1 : 0);
}

/// 足の行の数。
int _footRows(OspCell cell) => cell.dataCols < (_footK + _footNsym) * 8 ? 2 : 1;

/// 読めた帯。
class SwingOspBand {
  const SwingOspBand({required this.scene, required this.stageHeight, required this.rows, this.corrected = 0, this.cell = OspCell.image, this.imageWidth = ospBandWidth, this.imageHeight = 0});
  final OspCell cell;

  /// 読んだ画像の大きさ(帯を含む)。
  final int imageWidth, imageHeight;

  /// 舞台の幅 / 高さ。
  double get stageAspect => imageWidth / stageHeight;

  /// 画像の高さのうち舞台の割合(表示で帯を切り落とす)。
  double get stageFraction => imageHeight == 0 ? 1 : stageHeight / imageHeight;
  final SwingOspScene scene;

  /// 帯を除いた舞台の高さ(読んだ画像の画素で)。
  final int stageHeight;
  final int rows;

  /// 直したバイトの数。
  final int corrected;
}

List<List<int>> _blocks(List<int> payload) {
  final n = math.max(1, (payload.length + _blockK - 1) ~/ _blockK);
  final base = payload.length ~/ n, extra = payload.length % n;
  final out = <List<int>>[];
  var at = 0;
  for (var i = 0; i < n; i++) {
    final k = base + (i < extra ? 1 : 0);
    out.add(payload.sublist(at, at + k));
    at += k;
  }
  return out;
}

/// ブロックの長さ(中身の長さとブロックの数から、書いたときと同じ割り方で)。
List<int> _blockSizes(int len, int n) => [for (var i = 0; i < n; i++) len ~/ n + (i < len % n ? 1 : 0)];

List<int> _interleave(List<List<int>> cws) {
  final out = <int>[];
  final longest = cws.map((c) => c.length).reduce(math.max);
  for (var i = 0; i < longest; i++) {
    for (final c in cws) {
      if (i < c.length) out.add(c[i]);
    }
  }
  return out;
}

/// 帯の 1 マスずつのビット(行 × [ospDataCols])。足の行がいちばん下。
List<List<bool>> ospBandBits(List<int> payload, {OspCell cell = OspCell.image}) {
  final dataCols = cell.dataCols;
  final blocks = _blocks(payload);
  final body = iconThemeWhiten(_interleave([for (final b in blocks) IconThemeRs.gf8.encode(b, _blockNsym)]));
  final rows = ospBandRows(payload.length, cell: cell);
  final footRows = _footRows(cell);
  if (rows > ospMaxRows) throw SwingOspFormatError('too large: ${payload.length} bytes');
  final foot = iconThemeWhiten(IconThemeRs.gf8.encode([_magic0, _magic1, swingOspVersion, rows, payload.length >> 8, payload.length & 0xff, blocks.length], _footNsym));
  List<bool> bitsOf(List<int> bytes, int from) => [
        for (var c = 0; c < dataCols; c++)
          () {
            final i = from + c;
            final byte = i >> 3;
            return byte < bytes.length && (bytes[byte] >> (7 - (i & 7))) & 1 == 1;
          }(),
      ];
  return [
    for (var r = 0; r < rows - footRows; r++) bitsOf(body, r * dataCols),
    for (var r = 0; r < footRows; r++) bitsOf(foot, r * dataCols),
  ];
}

List<int> _bottomColor(Uint8List d, int w, int h) {
  var r = 0, g = 0, b = 0, n = 0;
  for (var y = math.max(0, h - 16); y < h; y++) {
    for (var x = 0; x < w; x += 4) {
      final i = (y * w + x) * 4;
      r += d[i];
      g += d[i + 1];
      b += d[i + 2];
      n++;
    }
  }
  return n == 0 ? [128, 128, 128] : [r ~/ n, g ~/ n, b ~/ n];
}

/// 帯の色(暗・明)。
(List<int>, List<int>) ospBandColors(Uint8List stage, int w, int h) {
  final ramp = iconThemeRamp(_bottomColor(stage, w, h));
  return (ramp.first, ramp.last);
}

/// 幅 [ospBandWidth] の舞台 RGBA [stage](高さ [h])の下に帯を足した RGBA と、その高さ。
/// 「📡Swing OSP」の文字は書かない(右の [ospLabelCols] 列は暗い色で塗っておくので、書く側が上に描く)。
(Uint8List, int) ospAppendBand(Uint8List stage, int h, List<int> payload, {OspCell cell = OspCell.image}) {
  const w = ospBandWidth;
  if (stage.length < w * h * 4) throw ArgumentError('stage must be $w px wide');
  final bits = ospBandBits(payload, cell: cell);
  final px = cell.px, dataCols = cell.dataCols;
  final bandH = bits.length * px;
  final out = Uint8List(w * (h + bandH) * 4)..setRange(0, w * h * 4, stage);
  final (dark, light) = ospBandColors(stage, w, h);
  for (var r = 0; r < bits.length; r++) {
    for (var col = 0; col < cell.cols; col++) {
      final on = col == 1 || (col >= _calCols && col < _calCols + dataCols && bits[r][col - _calCols]);
      final c = on ? light : dark;
      for (var y = h + r * px; y < h + (r + 1) * px; y++) {
        for (var x = col * px; x < (col + 1) * px; x++) {
          final p = (y * w + x) * 4;
          out[p] = c[0];
          out[p + 1] = c[1];
          out[p + 2] = c[2];
          out[p + 3] = 255;
        }
      }
    }
  }
  return (out, h + bandH);
}

/// [ospAppendBand] で書いた画像(縮め / 伸ばし、JPEG にされたもの)から場面を読む。帯が無い / 読めない → null。
SwingOspBand? ospReadBand(Uint8List d, int w, int h) {
  if (w < 128 || h < 16 || d.length < w * h * 4) return null;
  for (final cell in OspCell.values) {
    final r = _readBand(d, w, h, cell);
    if (r != null) return r;
  }
  return null;
}

SwingOspBand? _readBand(Uint8List d, int w, int h, OspCell cell) {
  final s = w / ospBandWidth;
  final px = cell.px, dataCols = cell.dataCols, footRows = _footRows(cell);
  double luma(int x, int y) {
    final i = (y * w + x) * 4;
    return 0.299 * d[i] + 0.587 * d[i + 1] + 0.114 * d[i + 2];
  }

  // マスの真ん中の 2×2(倍率に合わせる)の平均。
  double sample(int col, double cy) {
    final cx = (col * px + px / 2) * s;
    final half = math.max(0.5, s * px / 4);
    final x0 = (cx - half).round().clamp(0, w - 1), x1 = math.max(x0 + 1, (cx + half).round().clamp(0, w));
    final y0 = (cy - half).round().clamp(0, h - 1), y1 = math.max(y0 + 1, (cy + half).round().clamp(0, h));
    var sum = 0.0, n = 0;
    for (var y = y0; y < y1; y++) {
      for (var x = x0; x < x1; x++) {
        sum += luma(x, y);
        n++;
      }
    }
    return sum / n;
  }

  List<int>? rowBytes(double cy, int nbytes) {
    final dark = sample(0, cy), light = sample(1, cy);
    if (light - dark < 40) return null;
    final t = (dark + light) / 2;
    final out = List.filled(nbytes, 0);
    for (var c = 0; c < dataCols && (c >> 3) < nbytes; c++) {
      if (sample(_calCols + c, cy) > t) out[c >> 3] |= 0x80 >> (c & 7);
    }
    return out;
  }

  double rowY(int fromBottom) => h - (fromBottom * px + px / 2) * s;
  // 足の行(2 行に分けたときは上の行が先)。
  final footBits = <int>[];
  for (var r = footRows - 1; r >= 0; r--) {
    final b = rowBytes(rowY(r), (dataCols + 7) >> 3);
    if (b == null) return null;
    for (var c = 0; c < dataCols; c++) {
      footBits.add((b[c >> 3] >> (7 - (c & 7))) & 1);
    }
  }
  final footRaw = [
    for (var i = 0; i < _footK + _footNsym; i++) [for (var k = 0; k < 8; k++) footBits[i * 8 + k]].fold(0, (a, bit) => (a << 1) | bit),
  ];
  final List<int> foot;
  var corrected = 0;
  try {
    final (f, n) = IconThemeRs.gf8.decode(iconThemeWhiten(footRaw), _footNsym);
    foot = f;
    corrected += n;
  } on IconThemeRsError {
    return null;
  } on RangeError {
    return null;
  }
  if (foot[0] != _magic0 || foot[1] != _magic1 || foot[2] != swingOspVersion) return null;
  final rows = foot[3], len = (foot[4] << 8) | foot[5], nblocks = foot[6];
  if (rows < 2 || rows > ospMaxRows || nblocks < 1 || rows != ospBandRows(len, cell: cell)) return null;
  final bandTop = h - rows * px * s;
  if (bandTop < 1) return null;
  // 中身の行(上から)。
  final bits = <int>[];
  for (var r = 0; r < rows - footRows; r++) {
    final b = rowBytes(bandTop + (r * px + px / 2) * s, (dataCols + 7) >> 3);
    if (b == null) return null;
    for (var c = 0; c < dataCols; c++) {
      bits.add((b[c >> 3] >> (7 - (c & 7))) & 1);
    }
  }
  final sizes = _blockSizes(len, nblocks);
  final total = sizes.fold(0, (a, k) => a + k + _blockNsym);
  if (bits.length < total * 8) return null;
  final stream = iconThemeWhiten([
    for (var i = 0; i < total; i++) [for (var k = 0; k < 8; k++) bits[i * 8 + k]].fold(0, (a, bit) => (a << 1) | bit),
  ]);
  // 交互に並べたのを戻す。
  final cws = [for (var b = 0; b < nblocks; b++) <int>[]];
  final longest = sizes.reduce(math.max) + _blockNsym;
  var at = 0;
  for (var i = 0; i < longest; i++) {
    for (var b = 0; b < nblocks; b++) {
      if (i < sizes[b] + _blockNsym) cws[b].add(stream[at++]);
    }
  }
  final payload = <int>[];
  try {
    for (final cw in cws) {
      final (m, n) = IconThemeRs.gf8.decode(cw, _blockNsym);
      payload.addAll(m);
      corrected += n;
    }
    final scene = SwingOspScene.decode(payload);
    return SwingOspBand(scene: scene, stageHeight: bandTop.round(), rows: rows, corrected: corrected, cell: cell, imageWidth: w, imageHeight: h);
  } on IconThemeRsError {
    return null;
  } on SwingOspFormatError {
    return null;
  } on RangeError {
    return null;
  }
}
