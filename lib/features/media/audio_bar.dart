import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../l10n/l10n.dart';
import 'video_player.dart';

/// 再生バーが読む / 動かす口 (D-842)。実体は動画と同じ [VideoSession](video_player。iOS / Android / macOS / Web で
/// 音声も鳴る)。テストは作り物を渡す。
abstract interface class PlaybackSource implements Listenable {
  bool get ready;
  String? get error;
  bool get playing;
  Duration get position;
  Duration get duration;
  Future<void> toggle();
  Future<void> seekTo(Duration d);
}

/// 音声の再生バー (D-842): 左から 再生 / 一時停止・シークバー・時間(いま / 全体)。1 行に収める。
/// シークバーは指を離したときに 1 回だけ動かす(引いている間は位置の表示だけ。動画の操作 [VideoControls] は引いている間も
/// 動かすが、音声は細かく飛ばすと途切れて聞きにくいので)。
class AudioPlayerBar extends StatefulWidget {
  const AudioPlayerBar({super.key, required this.source, this.light = false});
  final PlaybackSource source;

  /// 明るい文字(暗い背景に直接置くとき)。false = テーマの onSurface。
  final bool light;

  @override
  State<AudioPlayerBar> createState() => _AudioPlayerBarState();
}

const audioBarKey = ValueKey('audio.bar');

class _AudioPlayerBarState extends State<AudioPlayerBar> {
  /// 引いている間の位置(0〜1)。null = 引いていない。
  double? _drag;

  @override
  Widget build(BuildContext context) {
    final color = widget.light ? Colors.white : Theme.of(context).colorScheme.onSurface;
    return ListenableBuilder(
      listenable: widget.source,
      builder: (context, _) {
        final s = widget.source;
        final enabled = s.ready && s.error == null;
        final total = s.duration;
        final canSeek = enabled && total > Duration.zero;
        final value = _drag ?? (total.inMilliseconds == 0 ? 0.0 : (s.position.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0));
        final shown = _drag == null ? s.position : Duration(milliseconds: (total.inMilliseconds * _drag!).round());
        return Row(key: audioBarKey, children: [
          RasqIconButton(
            key: const ValueKey('audio.play'),
            icon: s.playing ? Icons.pause_circle_filled : Icons.play_circle_fill,
            size: 32,
            color: color,
            tooltip: s.playing ? context.l10n.mediaVideoPause : context.l10n.mediaVideoPlay,
            onPressed: enabled ? s.toggle : null,
          ),
          Expanded(
            child: SliderTheme(
              data: SliderThemeData(trackHeight: 2, thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6), activeTrackColor: RasqColors.link, inactiveTrackColor: color.withValues(alpha: 0.3), thumbColor: RasqColors.link),
              child: Slider(
                key: const ValueKey('audio.seek'),
                semanticFormatterCallback: (_) => '${fmtDuration(shown)} / ${fmtDuration(total)}',
                value: value,
                onChanged: canSeek ? (v) => setState(() => _drag = v) : null,
                onChangeEnd: canSeek
                    ? (v) {
                        setState(() => _drag = null);
                        s.seekTo(Duration(milliseconds: (total.inMilliseconds * v).round()));
                      }
                    : null,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: RasqSpacing.sm),
            child: Text('${fmtDuration(shown)} / ${fmtDuration(total)}', key: const ValueKey('audio.time'), style: RasqTypography.caption.copyWith(color: color, fontFeatures: const [FontFeature.tabularFigures()])),
          ),
        ]);
      },
    );
  }
}

const audioFowId = 'fow.audio';

/// 音声の FOW (D-842): TL の音声のタイルの ▶ から。ファイル名 + 再生バー(押したので再生して開く)。閉じると止める。
/// 動画と違ってネイティブの PiP へは渡さない(絵が無い)。モバイルでも FOW。
Future<void> showAudioFow(WidgetRef ref, MediaItem item, {Post? post, int? column}) async {
  final manager = ref.read(overlayManagerProvider);
  if (manager.contains(audioFowId)) manager.close(audioFowId);
  final session = VideoSession(item, autoplay: true);
  try {
    await manager.showFow<void>(
      id: audioFowId,
      spec: FowSpec(title: item.fileName ?? appL10n.mediaAudioFowTitle, cancelText: appL10n.mediaVideoFowClose, initialHeightFactor: 0.22, minHeightFactor: 0.18, maxHeightFactor: 0.4, columnIndex: column ?? 0),
      builder: (context, _) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.md),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          AudioPlayerBar(source: session),
          ListenableBuilder(
            listenable: session,
            builder: (context, _) => session.error == null ? const SizedBox.shrink() : Text(session.error!, key: const ValueKey('audio.error'), style: RasqTypography.caption),
          ),
          if (post != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                key: const ValueKey('audio.fow.post'),
                icon: const Icon(Icons.open_in_new, size: 16),
                label: Text(context.l10n.mediaAudioOpenPost),
                onPressed: () {
                  context.pushPost(post);
                  manager.close(audioFowId);
                },
              ),
            ),
        ]),
      ),
    );
  } finally {
    session.dispose();
  }
}

/// タイルの ▶ (D-201 / D-842): 音声は [showAudioFow]、動画は [showVideoFow]。
Future<void> playMediaInline(WidgetRef ref, MediaItem item, {Post? post, int? column}) =>
    item.fileKind == MediaFileKind.audio ? showAudioFow(ref, item, post: post, column: column) : showVideoFow(ref, item, post: post, column: column);
