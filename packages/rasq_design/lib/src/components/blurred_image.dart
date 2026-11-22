import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../platform/media_image.dart';
import '../platform/media_policy.dart';

/// 隠したメディアのぼけた絵 (D-648): **最初の 1 コマ**を長辺 [side] 画素まで縮めて引き伸ばす。
///
/// `ResizeImage` だけではぼけない: エンジンは動く絵(GIF / APNG / 動く WebP)では縮小の指定を無視して元の大きさで復号するので、
/// 半透明のクッションの下に、くっきりした動く絵が透けていた。ここで 1 コマだけ取って縮め、あとのコマは描かない
/// (動きも見せない。背面のぼかしをタイルごとに掛けないのは D-550 のまま)。
///
/// 読めるまで・読めない絵・Web 版(`<img>` で出すことがあり画素を縮められない)は、無地で中身を出さない。
class RasqBlurredImage extends StatefulWidget {
  const RasqBlurredImage({super.key, required this.url, this.fit = BoxFit.cover});

  final Uri url;
  final BoxFit fit;

  /// 縮めた絵の長辺(画素)。
  static const side = 12;

  @override
  State<RasqBlurredImage> createState() => _RasqBlurredImageState();
}

class _RasqBlurredImageState extends State<RasqBlurredImage> {
  ImageProvider? _provider;
  ImageStream? _stream;
  ImageStreamListener? _listener;
  ui.Image? _tiny;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(RasqBlurredImage old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) _resolve();
  }

  void _resolve() {
    if (kIsWeb || !rasqMediaAllowed(context, widget.url)) return _reset();
    final provider = rasqMediaImage(context, widget.url, decodeWidth: RasqBlurredImage.side.toDouble());
    if (provider == _provider) return;
    _reset();
    _provider = provider;
    _stream = provider.resolve(createLocalImageConfiguration(context));
    _listener = ImageStreamListener(_onFrame, onError: (_, _) {});
    _stream!.addListener(_listener!);
  }

  void _onFrame(ImageInfo info, bool synchronous) {
    if (_tiny == null && mounted) {
      final tiny = _shrink(info.image);
      setState(() => _tiny = tiny);
      // 2 コマ目からは要らない。聞いている最中には外せないので、描いたあとに外す。
      final stream = _stream, listener = _listener;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && stream == _stream && listener == _listener) _unlisten();
      });
    }
    info.dispose();
  }

  static ui.Image _shrink(ui.Image from) {
    final k = RasqBlurredImage.side / math.max(from.width, from.height);
    final w = math.max(1, (from.width * k).round()), h = math.max(1, (from.height * k).round());
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawImageRect(
      from,
      Rect.fromLTWH(0, 0, from.width.toDouble(), from.height.toDouble()),
      Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      Paint()..filterQuality = FilterQuality.medium,
    );
    final picture = recorder.endRecording();
    final out = picture.toImageSync(w, h);
    picture.dispose();
    return out;
  }

  void _unlisten() {
    if (_listener case final l?) _stream?.removeListener(l);
    _stream = null;
    _listener = null;
  }

  void _reset() {
    _unlisten();
    _provider = null;
    _tiny?.dispose();
    _tiny = null;
  }

  @override
  void dispose() {
    _reset();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tiny = _tiny;
    return ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: tiny == null ? const SizedBox.expand() : SizedBox.expand(child: RawImage(image: tiny, fit: widget.fit, filterQuality: FilterQuality.medium)),
    );
  }
}
