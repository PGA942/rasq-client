import 'package:meta/meta.dart';

enum MediaType { image, video, gif, file }

/// One tile of a MediaGrid. Sensitive state is managed **per tile**
/// (原典: UI_Elements「センシティブ状態: タイル単位で独立管理」).
@immutable
class MediaItem {
  const MediaItem({
    required this.id,
    required this.type,
    required this.url,
    this.thumbnailUrl,
    this.alt,
    this.sensitive = false,
    this.duration,
    this.fileName,
    this.width,
    this.height,
    this.mimeType,
  });

  final String id;
  final MediaType type;
  final Uri url;
  final Uri? thumbnailUrl;
  final String? alt;
  final bool sensitive;

  /// For [MediaType.video].
  final Duration? duration;

  /// For [MediaType.file] (non-displayable formats).
  final String? fileName;
  final int? width;
  final int? height;

  /// SNS が返した MIME タイプ (D-841)。ファイルの種類([MediaFileKindOf.fileKind])の判定に使う。無ければ拡張子だけで見る。
  final String? mimeType;

  double? get aspectRatio => (width != null && height != null && height! > 0) ? width! / height! : null;

  MediaItem copyWith({bool? sensitive, String? alt}) => MediaItem(
        id: id,
        type: type,
        url: url,
        thumbnailUrl: thumbnailUrl,
        alt: alt ?? this.alt,
        sensitive: sensitive ?? this.sensitive,
        duration: duration,
        fileName: fileName,
        width: width,
        height: height,
        mimeType: mimeType,
      );

  @override
  bool operator ==(Object other) => other is MediaItem && other.id == id && other.sensitive == sensitive && other.alt == alt;

  @override
  int get hashCode => Object.hash(id, sensitive, alt);
}

/// [MediaType.file] の中身の種類 (D-841)。全画面のビューワーとタイルが、表示(再生)の手段を選ぶのに使う。
enum MediaFileKind { audio, csv, pdf, other }

const _audioExtensions = {'mp3', 'm4a', 'aac', 'wav', 'ogg', 'oga', 'opus', 'flac'};
const _csvExtensions = {'csv', 'tsv'};

extension MediaFileKindOf on MediaItem {
  /// ファイル名(無ければ URL の最後)の拡張子。小文字、無ければ空。
  String get fileExtension {
    final name = (fileName?.isNotEmpty ?? false) ? fileName! : (url.pathSegments.isEmpty ? '' : url.pathSegments.last);
    final dot = name.lastIndexOf('.');
    return dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
  }

  /// 種類。画像 / 動画 / GIF は [MediaFileKind.other]。MIME タイプを先に見て、決まらなければ拡張子で。
  MediaFileKind get fileKind {
    if (type != MediaType.file) return MediaFileKind.other;
    final mime = (mimeType ?? '').toLowerCase().split(';').first.trim();
    if (mime.startsWith('audio/')) return MediaFileKind.audio;
    if (mime == 'application/pdf') return MediaFileKind.pdf;
    if (mime == 'text/csv' || mime == 'application/csv' || mime == 'text/tab-separated-values') return MediaFileKind.csv;
    final ext = fileExtension;
    if (_audioExtensions.contains(ext)) return MediaFileKind.audio;
    if (ext == 'pdf') return MediaFileKind.pdf;
    if (_csvExtensions.contains(ext)) return MediaFileKind.csv;
    return MediaFileKind.other;
  }
}
