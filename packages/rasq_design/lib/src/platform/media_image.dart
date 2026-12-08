import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'low_resource.dart';
import 'media_fetch.dart';
import 'media_policy.dart';
import 'web_image.dart';

/// この面で [url] を描く画像 (セキュリティ確認 2026-10-09 の [11])。読んでよいかは先に [rasqMediaAllowed] で確かめること。
///
/// - ホストの画面([RasqMediaPolicy.unrestricted])/ `data:` / ホストが渡した URL([RasqMediaPolicy.allowedUrls]、
///   プラグインが選んだのではない)は、これまでどおり [NetworkImage](リダイレクトも追う)。
/// - プラグインが選んだ URL(宣言した接続先で許したもの)は [RasqPolicyNetworkImage]: リダイレクトの各ホップで方針を
///   確かめ直す(Web 版は追わない)。宣言した接続先が転送しても、宣言の外へはホストが送らない。
///
/// [decodeWidth] / [decodeHeight](論理ピクセル)を渡すと、その大きさ × 端末の画素比でデコードする(rasq-client D-550:
/// 前は 20〜40px の絵文字やアバターも元の大きさのまま全部の絵を展開していて、動く絵文字が多いとスクロールがカクついた)。
/// 片方だけなら縦横比を保つ。Web 版は `<img>` で出すことがあるので縮めない。
///
/// 低リソースモード([RasqLowResourceScope]、D-827)では、Web 版も縮める(XHR で読めた絵だけ縮む。`<img>` に落ちた絵は
/// そのまま出る)、動く絵は最初の 1 コマだけ([RasqStillImage])。
ImageProvider rasqMediaImage(BuildContext context, Uri url, {double? decodeWidth, double? decodeHeight}) {
  final image = RasqMediaPolicyScope.of(context).imageFor(url);
  final low = RasqLowResourceScope.of(context);
  final ImageProvider sized;
  if ((kIsWeb && !low) || (decodeWidth == null && decodeHeight == null)) {
    sized = image;
  } else {
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2.0;
    int? px(double? v) => v == null || !v.isFinite || v <= 0 ? null : (v * dpr).ceil();
    if (rasqUltraLowResource && decodeWidth != null && decodeHeight != null) {
      sized = ResizeImage(
        image,
        width: px(decodeWidth)?.clamp(1, 960),
        height: px(decodeHeight)?.clamp(1, 960),
        policy: ResizeImagePolicy.fit,
      );
    } else {
      sized = ResizeImage.resizeIfNeeded(px(decodeWidth), px(decodeHeight), image);
    }
  }
  return low ? RasqStillImage(sized) : sized;
}

extension RasqMediaPolicyImage on RasqMediaPolicy {
  /// [url] を描く画像([rasqMediaImage])。
  ImageProvider imageFor(Uri url) {
    // `data:` (rasq-client D-868): 端末のアプリの [NetworkImage] は HttpClient で読むので `data:` を読めない(Web 版は読める)。
    // 中身をそのまま絵にする。
    if (url.scheme.toLowerCase() == 'data' && !kIsWeb) {
      final image = rasqDataUriImage(url);
      if (image != null) return image;
    }
    if (isUnrestricted || url.scheme.toLowerCase() == 'data' || allowedUrls.contains(url.toString())) {
      return NetworkImage(url.toString(), webHtmlElementStrategy: rasqWebImageStrategy);
    }
    return RasqPolicyNetworkImage(url, this);
  }
}

/// 制限のある面の画像: ホストの通信([rasqFetchMedia])でリダイレクトを 1 つずつ方針に通して取り、デコードする。
/// キャッシュの鍵は URL(方針は含めない。キャッシュにあれば通信しないので、広い方針で取った絵を狭い面で使っても送り先は増えない)。
@immutable
class RasqPolicyNetworkImage extends ImageProvider<RasqPolicyNetworkImage> {
  const RasqPolicyNetworkImage(this.url, this.policy, {this.scale = 1.0});

  final Uri url;
  final RasqMediaPolicy policy;
  final double scale;

  @override
  Future<RasqPolicyNetworkImage> obtainKey(ImageConfiguration configuration) => SynchronousFuture<RasqPolicyNetworkImage>(this);

  @override
  ImageStreamCompleter loadImage(RasqPolicyNetworkImage key, ImageDecoderCallback decode) => MultiFrameImageStreamCompleter(
        codec: _load(key, decode),
        scale: key.scale,
        debugLabel: key.url.toString(),
        informationCollector: () => [DiagnosticsProperty<Uri>('URL', key.url)],
      );

  static Future<ui.Codec> _load(RasqPolicyNetworkImage key, ImageDecoderCallback decode) async {
    final bytes = await rasqFetchMedia(key.url, key.policy.allows);
    if (bytes.isEmpty) throw StateError('empty image: ${key.url}');
    return decode(await ui.ImmutableBuffer.fromUint8List(bytes));
  }

  @override
  bool operator ==(Object other) => other is RasqPolicyNetworkImage && other.url == url && other.scale == scale;

  @override
  int get hashCode => Object.hash(url, scale);

  @override
  String toString() => '${objectRuntimeType(this, 'RasqPolicyNetworkImage')}("$url", scale: $scale)';
}

final _dataImages = <String, MemoryImage>{};

/// `data:image/…` の URI の絵(読めない / 絵でなければ null)。同じ URI には同じ [MemoryImage] を返す(画像のキャッシュに当たる
/// ように。[MemoryImage] は中身のバイト列の同一性で比べる)。小さいもの(端末のアカウントのアイコンなど)向けで、32 個まで持つ。
MemoryImage? rasqDataUriImage(Uri url) {
  final key = url.toString();
  final hit = _dataImages.remove(key);
  if (hit != null) return _dataImages[key] = hit;
  final UriData? data;
  try {
    data = url.data;
  } catch (_) {
    return null;
  }
  if (data == null || !data.mimeType.toLowerCase().startsWith('image/')) return null;
  final Uint8List bytes;
  try {
    bytes = data.contentAsBytes();
  } catch (_) {
    return null;
  }
  if (bytes.isEmpty) return null;
  if (_dataImages.length >= 32) _dataImages.remove(_dataImages.keys.first);
  return _dataImages[key] = MemoryImage(bytes);
}
