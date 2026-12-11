// 投票の選択肢に付けるメディアの「どの選択肢か」の印 (D-888)。
//
// 投票(Misskey の `poll`)の選択肢は文字だけなので、選択肢ごとのメディアは投稿の添付として送り、**画像の上端の 1 段**に
// 「どの投票の何番目の選択肢か」を輝度 4 段のブロックで書く。仕組みはヘッダーの手がかり(D-591 `header_hint_codec.dart`)と
// 同じ(校正・白色化・RS・グレイ符号・輝度だけを読む・Chase 復号)で、形だけ正方形用に小さくした素の Dart。
//
// - 形: メディアを正方形(書くときは [pollMediaSide] 四方)に切り、上端に高さの 1/48 の正方形のブロックを横に 48 個。
//   左右の端の 4 個ずつが校正(左は暗 → 明、右は明 → 暗)、間の 40 個がデータ(1 個 2 ビット)= 10 バイト = 中身 4 +
//   RS(GF(2^8))訂正用 6(3 バイトまで直す)。
// - 中身(4 バイト): 印と版 1 / 投票の番号 2(下書きごとの乱数。同じ投稿の添付のうち、違う投票のものを見分ける)/
//   選択肢の番号 1(0 から)。
// - 色: 画像の上端の平均の色相で 4 段([iconThemeRamp])。
// - 画像でない添付(動画・ファイル)は画素に書けないので、ファイル名に同じ中身を書く([pollMediaFileName])。
import 'dart:math' as math;
import 'dart:typed_data';

import '../../theme/icon_theme/icon_theme_codec.dart' show IconThemeRs, IconThemeRsError, iconThemeRamp, iconThemeWhiten;

/// 書くときの一辺。
const pollMediaSide = 960;

/// 1 段のブロックの数。
const pollMediaCols = 48;
const _blk = pollMediaSide ~/ pollMediaCols; // 20
const _cal = 4;
const _nsym = 6;
const _k = 4;
const _magic = 0xC5; // 'C'hoice の v5(ヘッダーの 0xB1 と取り違えない値)
const _gray = [0, 1, 3, 2];

/// 読めた印。
class PollMediaTag {
  const PollMediaTag({required this.pollId, required this.choice, this.corrected = 0});

  /// 投票の番号(0〜65535)。
  final int pollId;

  /// 選択肢の番号(0 から)。
  final int choice;

  /// 直したバイト / ブロックの数(読めたものの確からしさの目安)。
  final int corrected;

  @override
  bool operator ==(Object other) => other is PollMediaTag && other.pollId == pollId && other.choice == choice;

  @override
  int get hashCode => Object.hash(pollId, choice);

  @override
  String toString() => 'PollMediaTag($pollId, $choice)';
}

/// 中身 → 4 バイト。
List<int> pollMediaPack(int pollId, int choice) => [_magic, (pollId >> 8) & 0xff, pollId & 0xff, choice & 0xff];

/// 4 バイト → 中身(印が違う → null)。
PollMediaTag? pollMediaUnpack(List<int> b, {int corrected = 0}) {
  if (b.length < _k || b[0] != _magic) return null;
  return PollMediaTag(pollId: (b[1] << 8) | b[2], choice: b[3], corrected: corrected);
}

double _luma(num r, num g, num b) => 0.299 * r + 0.587 * g + 0.114 * b;

/// [pollMediaSide] 四方の RGBA [d] の上端の平均の色。
List<int> _topColor(Uint8List d) {
  var r = 0, g = 0, b = 0, n = 0;
  for (var y = 0; y < _blk; y++) {
    for (var x = 0; x < pollMediaSide; x += 2) {
      final i = (y * pollMediaSide + x) * 4;
      r += d[i];
      g += d[i + 1];
      b += d[i + 2];
      n++;
    }
  }
  return [r ~/ n, g ~/ n, b ~/ n];
}

/// 1 段のブロックの輝度の段(0 = 暗 〜 3 = 明)を [pollMediaCols] 個。校正を含む。
List<int> pollMediaBandLevels(int pollId, int choice) {
  final cw = iconThemeWhiten(IconThemeRs.gf8.encode(pollMediaPack(pollId, choice), _nsym));
  return [
    for (var col = 0; col < pollMediaCols; col++)
      if (col < _cal)
        col
      else if (col >= pollMediaCols - _cal)
        pollMediaCols - 1 - col
      else
        _gray[(cw[(col - _cal) >> 2] >> (6 - 2 * ((col - _cal) & 3))) & 3],
  ];
}

/// [pollMediaSide] 四方の RGBA [d] の上端の 1 段に印を書く(その場で書き換える)。
void pollMediaEncode(Uint8List d, int pollId, int choice, {List<List<int>>? ramp}) {
  assert(d.length == pollMediaSide * pollMediaSide * 4);
  final colors = ramp ?? iconThemeRamp(_topColor(d));
  final levels = pollMediaBandLevels(pollId, choice);
  for (var col = 0; col < pollMediaCols; col++) {
    final c = colors[levels[col]];
    for (var y = 0; y < _blk; y++) {
      for (var x = col * _blk; x < (col + 1) * _blk; x++) {
        final p = (y * pollMediaSide + x) * 4;
        d[p] = c[0];
        d[p + 1] = c[1];
        d[p + 2] = c[2];
        d[p + 3] = 255;
      }
    }
  }
}

int _jsRound(double v) => (v + 0.5).floor();

/// 任意の大きさ [w]×[h] の RGBA [d](正方形に書いたものを、そのまま縮め / 伸ばしたもの)から印を読む。
/// 正方形に近くない / 校正の 4 段が順に並んでいない / RS が通らない / 印が違う → null。
PollMediaTag? pollMediaDecode(Uint8List d, int w, int h) {
  if (w < 96 || h < 96 || d.length < w * h * 4) return null;
  final ratio = w / h;
  if (ratio < 0.9 || ratio > 1.1) return null;
  // ブロックの真ん中(書いた 20px のうち 6〜14px)。
  final y0 = _jsRound(6 / pollMediaSide * h), y1 = math.max(y0 + 1, _jsRound(14 / pollMediaSide * h));
  double at(int col) {
    final x0 = _jsRound((col * _blk + 6) / pollMediaSide * w), x1 = math.max(x0 + 1, _jsRound((col * _blk + 14) / pollMediaSide * w));
    var s = 0.0, n = 0;
    for (var y = y0; y < y1 && y < h; y++) {
      for (var x = x0; x < x1 && x < w; x++) {
        final i = (y * w + x) * 4;
        s += _luma(d[i], d[i + 1], d[i + 2]);
        n++;
      }
    }
    return n == 0 ? 0 : s / n;
  }

  final mean = <double>[];
  for (var col = 0; col < _cal; col++) {
    final a = at(col), b = at(pollMediaCols - 1 - col);
    if ((a - b).abs() > 40) return null;
    mean.add((a + b) / 2);
  }
  if (!(mean[0] < mean[1] && mean[1] < mean[2] && mean[2] < mean[3] && mean[3] - mean[0] > 60)) return null;
  final cands = <List<(int, double)>>[];
  for (var col = _cal; col < pollMediaCols - _cal; col++) {
    final y = at(col);
    cands.add([for (var k = 0; k < 4; k++) (k, (y - mean[k]).abs())]..sort((a, b) => a.$2.compareTo(b.$2)));
  }
  List<int> bytesOf(List<int> levels) {
    final cw = List.filled(_k + _nsym, 0);
    for (var i = 0; i < levels.length; i++) {
      cw[i >> 2] |= _gray[levels[i]] << (6 - 2 * (i & 3));
    }
    return cw;
  }

  PollMediaTag? attempt(List<int> levels, int flipped) {
    try {
      final (bytes, n) = IconThemeRs.gf8.decode(iconThemeWhiten(bytesOf(levels)), _nsym);
      return pollMediaUnpack(bytes, corrected: n + flipped);
    } on IconThemeRsError {
      return null;
    } on RangeError {
      return null;
    }
  }

  final raw = [for (final c in cands) c.first.$1];
  final first = attempt(raw, 0);
  if (first != null) return first;
  // 自信の無いブロック 6 か所を 2 番目の候補に替えて試す(替える数の少ない順)。
  final order = [for (var i = 0; i < cands.length; i++) i]..sort((a, b) => (cands[a][1].$2 - cands[a][0].$2).compareTo(cands[b][1].$2 - cands[b][0].$2));
  final weak = order.take(6).toList();
  final masks = [for (var m = 1; m < 1 << weak.length; m++) m]..sort((a, b) => _bits(a).compareTo(_bits(b)));
  for (final m in masks) {
    final levels = [...raw];
    for (var k = 0; k < weak.length; k++) {
      if (m & (1 << k) != 0) levels[weak[k]] = cands[weak[k]][1].$1;
    }
    final r = attempt(levels, _bits(m));
    if (r != null) return r;
  }
  return null;
}

int _bits(int v) {
  var c = 0;
  for (var x = v; x != 0; x &= x - 1) {
    c++;
  }
  return c;
}

final _nameRe = RegExp(r'^rasqpoll-([0-9a-f]{4})-(\d{1,2})(?:[._-]|$)');

/// 画素に書けない添付(動画・ファイル)のファイル名: `rasqpoll-<投票 4 桁の 16 進>-<選択肢>-<元の名前>`。
String pollMediaFileName(int pollId, int choice, String original) {
  final base = original.isEmpty ? 'file' : original;
  return 'rasqpoll-${pollId.toRadixString(16).padLeft(4, '0')}-$choice-$base';
}

/// ファイル名の印(無ければ null)。
PollMediaTag? pollMediaTagFromName(String? name) {
  if (name == null) return null;
  final m = _nameRe.firstMatch(name.toLowerCase());
  if (m == null) return null;
  return PollMediaTag(pollId: int.parse(m.group(1)!, radix: 16), choice: int.parse(m.group(2)!));
}

/// 同じ投稿の添付の印から、その投稿の投票の選択肢 → 添付の番号を組む。違う投票の印が混ざっていれば、多いほうの投票だけ。
/// 1 つの選択肢に添付が 2 つ以上あれば先のもの。[choices] = 投票の選択肢の数。
Map<int, int> pollMediaAssign(Map<int, PollMediaTag> tags, int choices) {
  if (tags.isEmpty) return const {};
  final count = <int, int>{};
  for (final t in tags.values) {
    if (t.choice < choices) count[t.pollId] = (count[t.pollId] ?? 0) + 1;
  }
  if (count.isEmpty) return const {};
  final poll = (count.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key;
  final out = <int, int>{};
  final keys = tags.keys.toList()..sort();
  for (final mediaIndex in keys) {
    final t = tags[mediaIndex]!;
    if (t.pollId != poll || t.choice >= choices) continue;
    out.putIfAbsent(t.choice, () => mediaIndex);
  }
  return out;
}
