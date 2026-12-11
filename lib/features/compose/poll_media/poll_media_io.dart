import 'dart:async';
import 'dart:collection' show Queue;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:rasq_models/rasq_models.dart';

import '../../theme/icon_theme/bounded_image.dart';
import '../../theme/icon_theme/icon_theme_reader.dart' show iconThemeFetcherProvider;
import 'poll_media_codec.dart';

/// 投票の選択肢のメディアの印を書く / 読む (D-888)。中身の形は [pollMediaEncode]。
///
/// - 書く: コンポーザーで選択肢にメディアを付けたとき。真ん中で正方形に切って [pollMediaSide] 四方にし、上端に印を書いて
///   JPEG(品質 92)。書けない画像(読めない形式・動く GIF)は書かずにファイル名だけに印を付ける。
/// - 読む: 投票のある投稿の画像の添付だけ。画像の取り口はアイコンのテーマと同じ [iconThemeFetcherProvider]。
///   復号は別の isolate、同時に 2 つまで、URL ごとに覚える(読めなかったことも)。

/// [pollMediaWriteImage] に渡すもの。
class PollMediaWriteJob {
  const PollMediaWriteJob({required this.source, required this.pollId, required this.choice});
  final Uint8List source;
  final int pollId;
  final int choice;
}

/// 画像 → 正方形に切って印を書いた JPEG(読めない / 動く画像 → null)。
Uint8List? pollMediaWriteImage(PollMediaWriteJob job) {
  final im = decodeBounded(job.source, maxWidth: 8192, maxHeight: 8192);
  if (im == null || im.numFrames > 1) return null;
  final side = im.width < im.height ? im.width : im.height;
  final cropped = img.copyCrop(im, x: (im.width - side) ~/ 2, y: (im.height - side) ~/ 2, width: side, height: side);
  final sized = img.copyResize(cropped, width: pollMediaSide, height: pollMediaSide, interpolation: img.Interpolation.cubic);
  final d = Uint8List.fromList(sized.convert(numChannels: 4).getBytes(order: img.ChannelOrder.rgba));
  pollMediaEncode(d, job.pollId, job.choice);
  final out = img.Image.fromBytes(width: pollMediaSide, height: pollMediaSide, bytes: d.buffer, numChannels: 4);
  return Uint8List.fromList(img.encodeJpg(out, quality: 92));
}

/// 画像のバイト列 → 印(別の isolate で動く。読めなければ null)。
PollMediaTag? decodePollMediaBytes(Uint8List bytes) {
  final im = decodeBounded(bytes, maxWidth: 4096, maxHeight: 4096);
  if (im == null) return null;
  return pollMediaDecode(im.convert(numChannels: 4).getBytes(order: img.ChannelOrder.rgba), im.width, im.height);
}

const _cacheSize = 256;
const _maxConcurrent = 2;

/// URL ごとの結果と、取り / 復号の順番待ち(ヘッダーの手がかりの [HeaderHintCache] と同じ作り)。
class PollMediaTagCache {
  PollMediaTagCache(this._fetcher);
  final Future<Uint8List?> Function(Uri) _fetcher;
  final _done = <String, PollMediaTag?>{};
  final _pending = <String, Future<PollMediaTag?>>{};
  final _queue = Queue<Completer<void>>();
  var _running = 0;

  /// 覚えている結果(まだ読んでいなければ、読み終わっていなければ false)。
  (bool, PollMediaTag?) peek(String url) => _done.containsKey(url) ? (true, _done[url]) : (false, null);

  Future<PollMediaTag?> read(String url) {
    if (_done.containsKey(url)) return SynchronousFuture(_done[url]);
    return _pending[url] ??= _run(url);
  }

  Future<PollMediaTag?> _run(String url) async {
    if (_running >= _maxConcurrent) {
      final c = Completer<void>();
      _queue.add(c);
      await c.future;
    }
    _running++;
    PollMediaTag? tag;
    try {
      final uri = Uri.tryParse(url);
      final bytes = uri == null ? null : await _fetcher(uri);
      if (bytes != null) tag = kIsWeb ? decodePollMediaBytes(bytes) : await compute(decodePollMediaBytes, bytes);
    } catch (e) {
      debugPrint('poll media: $url unreadable: $e');
    } finally {
      _running--;
      if (_queue.isNotEmpty) _queue.removeFirst().complete();
    }
    _pending.remove(url);
    _done[url] = tag;
    while (_done.length > _cacheSize) {
      _done.remove(_done.keys.first);
    }
    return tag;
  }
}

final pollMediaTagCacheProvider = Provider<PollMediaTagCache>((ref) => PollMediaTagCache(ref.watch(iconThemeFetcherProvider)));

/// 画像 [url] の印(無い / 読めない → null)。
final pollMediaTagProvider = FutureProvider.family<PollMediaTag?, String>((ref, url) => ref.watch(pollMediaTagCacheProvider).read(url));

/// 添付 [m] の印。ファイル名に印があればそれ(動画・ファイル)、無ければ画像の上端を読む(画像だけ)。
PollMediaTag? watchPollMediaTag(WidgetRef ref, MediaItem m) {
  final byName = pollMediaTagFromName(m.fileName);
  if (byName != null) return byName;
  if (m.type != MediaType.image) return null;
  return ref.watch(pollMediaTagProvider(m.url.toString())).value;
}

/// 投票のある投稿 [post] の、選択肢 → 添付の番号(投票が無い / 印の付いた添付が無い → 空)。
Map<int, int> watchPollMediaAssignment(WidgetRef ref, Post post) {
  final poll = post.poll;
  if (poll == null || post.media.isEmpty) return const {};
  final tags = <int, PollMediaTag>{};
  for (var i = 0; i < post.media.length; i++) {
    final t = watchPollMediaTag(ref, post.media[i]);
    if (t != null) tags[i] = t;
  }
  return pollMediaAssign(tags, poll.options.length);
}
