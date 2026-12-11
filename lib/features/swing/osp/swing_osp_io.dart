import 'dart:async';
import 'dart:ui' show Size;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:pro_video_editor/pro_video_editor.dart' as pve;
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';

import '../../../app/providers.dart';
import '../../../text/inline_spans.dart';
import '../../theme/icon_theme/bounded_image.dart';
import '../../theme/icon_theme/icon_theme_reader.dart' show iconThemeFetcherProvider;
import 'swing_osp_band.dart';

/// Swing OSP の投稿を見つけて、帯と、サムネイルの元を集める (D-894)。
///
/// - 見つけ方(タイムラインで全部の画像を読みに行かないため): 1 枚目の添付の幅が [ospBandWidth](書き出しはいつもこの幅、
///   SNS が縮めなければそのまま届く)か、本文に「Swing OSP」とある投稿だけを読む。
/// - 帯の読み方: 画像はその画像、動画は SNS が作った表紙(1 コマ目)の画像。表紙で読めなければ、開いたときに動画そのものから
///   1 コマ取り出す([ospBandFromVideo])。
bool mayCarrySwingOsp(Post p) {
  if (p.media.isEmpty) return false;
  final m = p.media.first;
  if (m.type != MediaType.image && m.type != MediaType.video && m.type != MediaType.gif) return false;
  return m.width == ospBandWidth || p.body.toLowerCase().contains('swing osp');
}

/// 画像のバイト列 → 帯(別の isolate で動く)。
SwingOspBand? decodeSwingOspBytes(Uint8List bytes) {
  final im = decodeBounded(bytes, maxWidth: 4096, maxHeight: 8192);
  if (im == null) return null;
  return ospReadBand(im.convert(numChannels: 4).getBytes(order: img.ChannelOrder.rgba), im.width, im.height);
}

/// 画像の URL ごとの帯(読めなかったことも覚える)。
final swingOspBandProvider = FutureProvider.family<SwingOspBand?, String>((ref, url) async {
  final bytes = await ref.read(iconThemeFetcherProvider)(Uri.parse(url));
  if (bytes == null) return null;
  return compute(decodeSwingOspBytes, bytes);
});

/// 帯を読む画像の URL(画像はそのもの、動画は表紙)。
Uri? ospBandImageUrl(MediaItem m) => switch (m.type) {
      MediaType.image => m.url,
      MediaType.video || MediaType.gif => m.thumbnailUrl,
      _ => null,
    };

/// 投稿の帯(まだ読み終わっていない / 帯が無い → null)。
SwingOspBand? watchSwingOspBand(WidgetRef ref, Post post) {
  if (!mayCarrySwingOsp(post)) return null;
  final url = ospBandImageUrl(post.media.first);
  if (url == null) return null;
  return ref.watch(swingOspBandProvider(url.toString())).value;
}

/// 動画そのものから 1 コマ取り出して帯を読む(表紙で読めないとき)。
Future<SwingOspBand?> ospBandFromVideo(MediaItem m) async {
  if (kIsWeb) return null;
  try {
    final w = (m.width ?? ospBandWidth).toDouble(), h = (m.height ?? ospBandWidth).toDouble();
    final frames = await pve.ProVideoEditor.instance.getThumbnails(pve.ThumbnailConfigs(
      video: pve.EditorVideo.network(m.url.toString()),
      outputSize: Size(w, h),
      timestamps: const [Duration(milliseconds: 500)],
      boxFit: pve.ThumbnailBoxFit.contain,
      outputFormat: pve.ThumbnailFormat.png,
    ));
    if (frames.isEmpty) return null;
    return await compute(decodeSwingOspBytes, frames.first);
  } catch (e) {
    debugPrint('swing osp: video frame: $e');
    return null;
  }
}

/// 本文のリンク(出てくる順。メンション・ハッシュタグは入れない)。Bluesky の外部リンクのカードは最後に足す。
List<Uri> ospPostLinks(Post p) {
  final out = <Uri>[];
  void walk(List<RasqSpan> spans) {
    for (final s in spans) {
      if (s is RasqLinkSpan && (s.url.isScheme('https') || s.url.isScheme('http')) && !out.contains(s.url)) out.add(s.url);
      if (s is RasqTransformSpan) walk(s.children);
    }
  }

  walk(InlineSpans.parse(p.body));
  if (p.linkUrl case final u? when !out.contains(u)) out.add(u);
  return out;
}

/// 作者が自分に続けた返信(スレッド、古い順)。
final swingOspThreadProvider = FutureProvider.autoDispose.family<List<Post>, Post>((ref, post) async {
  final session = ref.read(sessionForAccountProvider(post.account.key));
  if (session == null) return const [];
  final thread = await session.thread(post.id);
  // 作者の返信を、自分の投稿へのつながりをたどって集める(ほかの人の返信の下に作者が書いたものは入れない)。
  final mine = <String>{post.id};
  final out = <Post>[];
  for (final d in thread.descendants) {
    if (d.author.id == post.author.id && d.replyToId != null && mine.contains(d.replyToId)) {
      mine.add(d.id);
      out.add(d);
    }
  }
  return out;
});
