import 'dart:async';
import 'dart:io' show Platform;

import 'package:super_clipboard/super_clipboard.dart' as clip show DataReader, SimpleFileFormat;
import 'package:super_drag_and_drop/super_drag_and_drop.dart' as dnd;
import 'package:super_native_extensions/raw_drag_drop.dart' as raw;
import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show HitTestResult;
import 'package:flutter/material.dart';
import 'package:rasq_design/rasq_design.dart';

import '../../l10n/l10n.dart';
import 'media_file_pick.dart';

/// 他のアプリからコンポーザーへメディアを落とす (D-571)。
///
/// - super_drag_and_drop の受け口を使い、利用できない環境では desktop_drop で受ける。
/// - 重なっているコンポーザー(ページ常駐の stick の上に開いた FOW のコンポーザーなど)は、**落とした位置でいちばん上に
///   描かれているもの**だけが受ける(desktop_drop は重なりを見ないので、位置で当たり判定をする)。
/// - 添付の上限・種類は、ボタンから選ぶときと同じ([planMediaDrop])。

/// 落としたファイル 1 つ。
@immutable
class DroppedMediaFile {
  const DroppedMediaFile({required this.name, required this.read, this.mimeType});
  final String name;

  /// 渡してきた側の MIME(無いことが多い)。
  final String? mimeType;
  final Future<Uint8List> Function() read;
}

/// 画像の拡張子 → MIME(ドロップは MIME が付かないことが多い。デスクトップの Finder など)。
const _imageMime = {
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'png': 'image/png',
  'gif': 'image/gif',
  'webp': 'image/webp',
  'heic': 'image/heic',
  'heif': 'image/heif',
  'avif': 'image/avif',
  'bmp': 'image/bmp',
};

/// 添付にできるメディアの MIME(画像 / 動画 / 音声)。メディアでなければ null。
String? droppedMediaMime(String name, {String? reported}) {
  if (reported != null && reported.startsWith('image/')) return reported;
  final av = mediaMimeFor(name, reported: reported);
  if (av != null) return av;
  final dot = name.lastIndexOf('.');
  if (dot < 0) return null;
  return _imageMime[name.substring(dot + 1).toLowerCase()];
}

/// 落としたものの振り分け。
@immutable
class MediaDropPlan {
  const MediaDropPlan({required this.accepted, required this.notMedia, required this.overLimit});

  /// 添付に入れるもの(落とした順)と、その MIME。
  final List<(DroppedMediaFile, String)> accepted;

  /// メディアではないので入れないもの(名前)。
  final List<String> notMedia;

  /// 上限を超えたので入れなかった数(メディアのうち)。
  final int overLimit;
}

/// [current] 件付いているコンポーザーに、上限 [max] 件で落としたときの振り分け。先に落としたものから入る。
MediaDropPlan planMediaDrop(List<DroppedMediaFile> files, {required int current, required int max}) {
  final accepted = <(DroppedMediaFile, String)>[];
  final notMedia = <String>[];
  var over = 0;
  for (final f in files) {
    final mime = droppedMediaMime(f.name, reported: f.mimeType);
    if (mime == null) {
      notMedia.add(f.name);
    } else if (current + accepted.length >= max) {
      over++;
    } else {
      accepted.add((f, mime));
    }
  }
  return MediaDropPlan(accepted: accepted, notMedia: notMedia, overLimit: over);
}

/// コンポーザーの上に落とせるようにする枠。ホバー中は枠と案内を重ねる。
class ComposerMediaDropTarget extends StatefulWidget {
  const ComposerMediaDropTarget({super.key, required this.child, required this.onDrop, this.remaining, this.max, this.hint, this.blockedReason, this.enabled = true, this.files = false, this.onDropText})
      : assert(hint != null || (remaining != null && max != null));
  final Widget child;
  final FutureOr<void> Function(List<DroppedMediaFile>) onDrop;

  /// メディアでないファイルも受ける(書き出しのデータの zip / json / html / csv / txt など、D-752)。知らない形式は、
  /// 渡してきた側の形式のまま読む。
  final bool files;

  /// 文字 / URL を落としたとき(ファイルが無い項目、D-752)。null なら文字は受けない。
  final FutureOr<void> Function(String text)? onDropText;

  /// あと何件付けられるか。
  final int? remaining;
  final int? max;
  final String? hint;

  /// 付けられない理由(RASQ の文字だけの返信など)。あれば、ホバー中にこれを出し、落としても受けない。
  final String? blockedReason;

  /// false = 受けない(送っている間 / 前に別の画面が重なっている間)。
  final bool enabled;

  @override
  State<ComposerMediaDropTarget> createState() => _ComposerMediaDropTargetState();
}

class _ComposerMediaDropTargetState extends State<ComposerMediaDropTarget> {
  final _marker = GlobalKey();
  bool _hover = false;

  /// 位置 [global] で、いちばん上に描かれているのがこの枠の中か(上に FOW などが重なっていれば false)。
  bool _onTop(Offset global) {
    final box = _marker.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached) return false;
    final result = HitTestResult();
    WidgetsBinding.instance.hitTestInView(result, global, View.of(context).viewId);
    for (final e in result.path) {
      // いちばん上(先頭)から見て、この枠より先に「指を止めるもの」(FOW のバリアなど、別の部品の根)があっても、
      // 経路にこの枠が入っていれば、その部品はこの枠の中にある。
      if (identical(e.target, box)) return true;
    }
    return false;
  }

  void _setHover(bool v) {
    if (_hover != v && mounted) setState(() => _hover = v);
  }

  static final Future<bool> _native = _nativeAvailable();
  static Future<bool> _nativeAvailable() async {
    try {
      await raw.DropContext.instance();
      await raw.DragContext.instance();
      return true;
    } catch (e) {
      debugPrint('media drop: native drag and drop unavailable: $e');
      return false;
    }
  }

  /// iOS / Android は desktop_drop が無い (D-751、ユーザー指摘 2026-11-28「iPad で効かない」): 必ず super_drag_and_drop を使う
  /// (前は準備の確かめが通らないと desktop_drop に落ち、iPad では何も起きなかった)。
  static final bool _mobile = !kIsWeb && (Platform.isIOS || Platform.isAndroid);

  static const _formats = {
    dnd.Formats.png: 'image/png', dnd.Formats.jpeg: 'image/jpeg', dnd.Formats.gif: 'image/gif',
    dnd.Formats.webp: 'image/webp', dnd.Formats.heic: 'image/heic', dnd.Formats.heif: 'image/heif',
    dnd.Formats.bmp: 'image/bmp', dnd.Formats.svg: 'image/svg+xml', dnd.Formats.tiff: 'image/tiff',
    dnd.Formats.mp4: 'video/mp4', dnd.Formats.mov: 'video/quicktime', dnd.Formats.m4v: 'video/x-m4v',
    dnd.Formats.webm: 'video/webm', dnd.Formats.mkv: 'video/x-matroska',
    dnd.Formats.mp3: 'audio/mpeg', dnd.Formats.m4a: 'audio/mp4', dnd.Formats.aac: 'audio/aac',
    dnd.Formats.wav: 'audio/wav', dnd.Formats.flac: 'audio/flac', dnd.Formats.oga: 'audio/ogg', dnd.Formats.opus: 'audio/opus',
  };

  /// 書き出しのデータなど、メディアでないファイルの形式 (D-752)。
  static const _fileFormats = {
    dnd.Formats.zip: 'application/zip', dnd.Formats.json: 'application/json', dnd.Formats.csv: 'text/csv',
    dnd.Formats.htmlFile: 'text/html', dnd.Formats.plainTextFile: 'text/plain',
  };

  Map<dnd.FileFormat, String> get _accepted => {..._formats, if (widget.files) ..._fileFormats};

  Future<void> _receive(dnd.PerformDropEvent event) async {
    _setHover(false);
    debugPrint('media drop: ${event.session.items.length} item(s) at ${event.position.global}, onTop=${_onTop(event.position.global)}');
    if (!_onTop(event.position.global) || widget.blockedReason != null || !widget.enabled) return;
    final files = <DroppedMediaFile>[];
    final texts = <String>[];
    for (final item in event.session.items) {
      final reader = item.dataReader;
      if (reader == null) continue;
      final accepted = _accepted;
      final available = accepted.keys.where(reader.canProvide);
      dnd.FileFormat? format = available.where((f) => !reader.isSynthesized(f)).firstOrNull ?? available.firstOrNull;
      // 知らない形式のファイル(.car など)は、渡してきた側の形式のまま (D-752)。
      if (format == null && widget.files) {
        final pf = reader.platformFormats.where((f) => !f.startsWith('public.utf8') && f != 'public.url' && f != 'public.plain-text').firstOrNull;
        if (pf != null) format = clip.SimpleFileFormat(uniformTypeIdentifiers: [pf], mimeTypes: [pf], fallbackFormats: [pf]);
      }
      if (format == null) {
        // 文字 / URL (D-752)。
        if (widget.onDropText != null) {
          final t = await _readText(reader);
          if (t != null && t.trim().isNotEmpty) {
            texts.add(t.trim());
            continue;
          }
        }
        debugPrint('media drop: no supported format in ${reader.platformFormats}');
        continue;
      }
      final f = format;
      final mime = accepted[f];
      final name = await reader.getSuggestedName() ?? (mime == null ? 'file' : 'media.${mime.split('/').last}');
      files.add(DroppedMediaFile(name: name, mimeType: mime, read: () {
        final result = Completer<Uint8List>();
        final progress = reader.getFile(f, (file) async {
          try { result.complete(await file.readAll()); } catch (e, st) { result.completeError(e, st); }
        }, onError: (e) { if (!result.isCompleted) result.completeError(e); });
        if (progress == null && !result.isCompleted) result.completeError(StateError('Unavailable drop'));
        return result.future;
      }));
    }
    if (!mounted) return;
    if (files.isNotEmpty) await widget.onDrop(files);
    if (texts.isNotEmpty && files.isEmpty) await widget.onDropText?.call(texts.join('\n'));
  }

  /// 項目の URL / 文字を読む(無ければ null)。
  static Future<String?> _readText(clip.DataReader reader) async {
    Future<T?> read<T extends Object>(dnd.ValueFormat<T> f) {
      if (!reader.canProvide(f)) return Future.value();
      final c = Completer<T?>();
      final progress = reader.getValue<T>(f, (T? v) => c.complete(v), onError: (_) => c.complete());
      if (progress == null) c.complete();
      return c.future;
    }

    final uri = await read(dnd.Formats.uri);
    if (uri != null) return uri.uri.toString();
    return read(dnd.Formats.plainText);
  }

  Future<void> _done(DropDoneDetails d) async {
    _setHover(false);
    if (!_onTop(d.globalPosition)) return;
    final files = <DroppedMediaFile>[];
    for (final item in d.files) {
      if (item is DropItemDirectory) {
        files.add(DroppedMediaFile(name: item.name, read: () async => Uint8List(0)));
        continue;
      }
      final bookmark = item.extraAppleBookmark;
      files.add(DroppedMediaFile(
        name: item.name,
        mimeType: item.mimeType,
        read: () async {
          // macOS の砂場 (D-571): アプリの外から落としたファイルは、ブックマークで読む許しを取ってから読む。
          final scoped = !kIsWeb && bookmark != null && bookmark.isNotEmpty && await DesktopDrop.instance.startAccessingSecurityScopedResource(bookmark: bookmark);
          try {
            return await item.readAsBytes();
          } finally {
            if (scoped) await DesktopDrop.instance.stopAccessingSecurityScopedResource(bookmark: bookmark);
          }
        },
      ));
    }
    if (files.isNotEmpty && widget.blockedReason == null) widget.onDrop(files);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l = context.l10n;
    final blocked = widget.blockedReason;
    final full = widget.remaining != null && widget.remaining! <= 0;
    final ok = blocked == null && !full;
    final message = blocked ?? widget.hint ?? (full ? l.composeDropFull(widget.max!) : l.composeDropHint(widget.remaining!));
    final color = ok ? scheme.primary : scheme.error;
    final content = Stack(children: [
        // 当たり判定の印(この中に当たれば、このコンポーザーが前にある)。
        Listener(key: _marker, behavior: HitTestBehavior.translucent, child: widget.child),
        if (_hover)
          Positioned.fill(
            child: IgnorePointer(
              child: Container(
                key: const ValueKey('composer.drop.hover'),
                margin: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.08),
                  border: Border.all(color: color, width: 2),
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.md, vertical: RasqSpacing.sm),
                  decoration: BoxDecoration(color: scheme.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: color)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(ok ? Icons.add_photo_alternate_outlined : Icons.block, size: 18, color: color),
                    const SizedBox(width: 6),
                    Flexible(child: Text(message, key: const ValueKey('composer.drop.message'), style: RasqTypography.bodySmall.copyWith(color: color))),
                  ]),
                ),
              ),
            ),
          ),
      ]);
    if (!widget.enabled) return content;
    return FutureBuilder<bool>(future: _native, builder: (context, snapshot) {
      if (snapshot.data != true && !_mobile) {
        return DropTarget(onDragEntered: (d) => _setHover(_onTop(d.globalPosition)),
          onDragUpdated: (d) => _setHover(_onTop(d.globalPosition)), onDragExited: (_) => _setHover(false),
          onDragDone: _done, child: content);
      }
      return dnd.DropRegion(formats: [..._accepted.keys, dnd.Formats.fileUri, dnd.Formats.webUnknown, if (widget.onDropText != null) ...[dnd.Formats.uri, dnd.Formats.plainText]],
        onDropOver: (e) {
          final over = _onTop(e.position.global);
          _setHover(over);
          return over && ok && e.session.allowedOperations.contains(dnd.DropOperation.copy) ? dnd.DropOperation.copy : dnd.DropOperation.none;
        },
        onDropLeave: (_) => _setHover(false), onDropEnded: (_) => _setHover(false),
        onPerformDrop: _receive, child: content,
      );
    });
  }
}
