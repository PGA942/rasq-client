import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/l10n.dart';

/// 動画 / 音声のファイルを選ぶ (D-250)。image_picker のギャラリーは音声を出せないので、ファイル選択から。
const mediaVideoExtensions = ['mp4', 'mov', 'm4v', 'webm', 'mkv'];
const mediaAudioExtensions = ['mp3', 'm4a', 'aac', 'wav', 'ogg', 'oga', 'opus', 'flac'];

const _audioMime = {'mp3': 'audio/mpeg', 'm4a': 'audio/mp4', 'aac': 'audio/aac', 'wav': 'audio/wav', 'ogg': 'audio/ogg', 'oga': 'audio/ogg', 'opus': 'audio/opus', 'flac': 'audio/flac'};
const _videoMime = {'mp4': 'video/mp4', 'mov': 'video/quicktime', 'm4v': 'video/x-m4v', 'webm': 'video/webm', 'mkv': 'video/x-matroska'};

/// ファイル名(拡張子)から MIME。選択ダイアログは MIME を返さないことが多い(デスクトップ)。
/// 端末が返した MIME([reported])が動画 / 音声ならそれを優先する。分からなければ null。
/// ただし**拡張子が音声なら音声** (D-942): m4a は MP4 の入れ物なので、端末によっては `video/mp4` と返す。動画として開くと
/// 絵の無い動画(0×0)になり、書き出しが失敗していた。
String? mediaMimeFor(String name, {String? reported}) {
  final dot = name.lastIndexOf('.');
  final ext = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
  final audio = _audioMime[ext];
  if (audio != null && (reported == null || !reported.startsWith('audio/'))) return audio;
  if (reported != null && (reported.startsWith('video/') || reported.startsWith('audio/'))) return reported;
  if (dot < 0) return null;
  return _videoMime[ext];
}

/// 選択ダイアログ(テストで差し替える)。
final mediaFilePickerProvider = Provider<Future<XFile?> Function()>((ref) => () => openFile(acceptedTypeGroups: [
      XTypeGroup(label: appL10n.composeMediaPickTypeLabel, extensions: const [...mediaVideoExtensions, ...mediaAudioExtensions], mimeTypes: const ['video/*', 'audio/*'], uniformTypeIdentifiers: const ['public.movie', 'public.audio']),
    ]));

/// どんなファイルでも選ぶ(投票の選択肢の「ファイル」、D-888。テストで差し替える)。
final anyFilePickerProvider = Provider<Future<XFile?> Function()>((ref) => () => openFile());
