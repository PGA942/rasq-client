import 'dart:typed_data';

import 'package:image/image.dart' as img;

enum MediaExportFormat {
  png('PNG', 'image/png', 'png'),
  jpeg('JPEG', 'image/jpeg', 'jpg'),
  gif('GIF', 'image/gif', 'gif'),
  mp4('MP4', 'video/mp4', 'mp4');

  const MediaExportFormat(this.label, this.mimeType, this.extension);
  final String label;
  final String mimeType;
  final String extension;

  String nameFor(String source) {
    final dot = source.lastIndexOf('.');
    return '${dot > 0 ? source.substring(0, dot) : source}.$extension';
  }
}

class MediaExportOptions {
  const MediaExportOptions(this.format, this.compression);
  final MediaExportFormat format;
  final int compression;

  int? videoBitrate(int source) {
    final original = source > 0 ? source : 8000000;
    if (compression == 0) return source > 0 ? source : null;
    return (original * (100 - compression) / 100).round().clamp(1, original);
  }
}

Uint8List encodeMediaImage(Uint8List bytes, MediaExportOptions options) {
  final image = img.decodeImage(bytes);
  if (image == null) throw const FormatException('Image could not be decoded');
  final compression = options.compression;
  return switch (options.format) {
    MediaExportFormat.png => img.encodePng(
      image,
      level: (compression / 10).round(),
    ),
    MediaExportFormat.jpeg => img.encodeJpg(image, quality: 100 - compression),
    MediaExportFormat.gif => _gifEncoder(compression).encode(image),
    MediaExportFormat.mp4 => throw ArgumentError.value(options.format),
  };
}

img.GifEncoder _gifEncoder(int compression) =>
    img.GifEncoder(numColors: 256 >> (compression ~/ 20));

Uint8List encodeMediaGif(List<Uint8List> frames, int delayCs, int compression) {
  final encoder = _gifEncoder(compression);
  for (final bytes in frames) {
    final frame = img.decodePng(bytes);
    if (frame == null) {
      throw const FormatException('GIF frame could not be decoded');
    }
    encoder.addFrame(frame, duration: delayCs);
  }
  final data = encoder.finish();
  if (data == null) throw const FormatException('No GIF frames');
  return data;
}
