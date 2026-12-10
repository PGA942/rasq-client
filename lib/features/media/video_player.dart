import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:video_player/video_player.dart';

import '../../app/navigation.dart';
import '../../backend/limited_http.dart';
import '../../l10n/l10n.dart';
import '../../app/providers.dart';

import '../../app/fow_menu.dart';
import 'audio_bar.dart' show PlaybackSource;
import 'native_video_pip.dart';

/// 動画の再生 (D-201): 1 本の動画のセッション(video_player のコントローラー + 状態)。
/// 初期化できない環境(テスト / 未対応形式)は [error] に落ちる。
/// [autoplay] は準備ができ次第再生する(全画面ビューワー、D-202)。[hold] の間は再生しない
/// (全画面表示プラグインが起動している間)。
/// 動画の設定 (D-238「ピクチャインピクチャ」、設定エリア `appearance.video`): アプリの根が設定の変化で書き換える。
class VideoPrefs {
  static bool autoplay = true;
  static double defaultSpeed = 1.0;
  static bool pipKeepPosition = true;
}

/// http の動画を手元に落とすときの上限 (#6)。
const videoFallbackMaxBytes = 256 * 1024 * 1024;
const videoFallbackTimeout = Duration(minutes: 3);

class VideoSession extends ChangeNotifier implements PlaybackSource {
  VideoSession(this.item, {this.autoplay = false, this.startAt}) {
    _init();
  }
  final MediaItem item;
  final bool autoplay;

  /// 開始位置(PiP へ移るときに再生位置を引き継ぐ、D-204)。
  final Duration? startAt;
  VideoPlayerController? controller;
  @override
  String? error;
  @override
  bool ready = false;
  double speed = 1;
  bool _disposed = false;
  bool _hold = false;
  static const speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];

  /// http の動画を手元に落としたもの(あれば、閉じるときに消す)。
  File? _local;

  /// OS のプレイヤーが http を断ったとき (ATS。-1022) の逃げ道: アプリの側で落として、ファイルとして再生する。
  String? get cachedFile => _local?.path;

  Future<VideoPlayerController> _open() async {
    final direct = VideoPlayerController.networkUrl(item.url);
    try {
      await direct.initialize();
      return direct;
    } catch (_) {
      // 待たない: 作るのに失敗した再生器の dispose は、終わらないことがある。
      direct.dispose().ignore();
      if (item.url.scheme != 'http' || kIsWeb) rethrow;
    }
    // 上限つきで、ファイルへ順に書く (セキュリティ確認 2026-11-11 の #6): 全部をメモリに貯めない。上限 / 期限 / 閉じたら
    // 通信を取り消し、途中のファイルも消す。
    final dir = await Directory.systemTemp.createTemp('rasq_video');
    final path = item.url.path.toLowerCase();
    final f = File('${dir.path}/video${path.endsWith('.webm') ? '.webm' : path.endsWith('.mov') ? '.mov' : '.mp4'}');
    try {
      await getLimitedToFile(item.url, f, maxBytes: videoFallbackMaxBytes, timeout: videoFallbackTimeout, cancelled: () => _disposed);
    } catch (_) {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
      rethrow;
    }
    _local = f;
    final c = VideoPlayerController.file(f);
    await c.initialize();
    return c;
  }

  Future<void> _init() async {
    try {
      final c = await _open();
      if (_disposed) {
        await c.dispose();
        _dropLocal();
        return;
      }
      controller = c;
      c.addListener(notifyListeners);
      await c.setLooping(true);
      if (startAt != null && startAt! > Duration.zero) await c.seekTo(startAt!);
      ready = true;
      // 既定の再生速度 / 自動再生 (D-238)。
      speed = VideoPrefs.defaultSpeed;
      if (speed != 1.0) await c.setPlaybackSpeed(speed);
      if (autoplay && VideoPrefs.autoplay && !_hold) await c.play();
      if (!_disposed) notifyListeners();
    } catch (e) {
      if (_disposed) return;
      error = appL10n.mediaVideoCannotPlay('$e');
      notifyListeners();
    }
  }

  @override
  bool get playing => controller?.value.isPlaying ?? false;
  @override
  Duration get position => controller?.value.position ?? Duration.zero;
  @override
  Duration get duration => controller?.value.duration ?? Duration.zero;

  /// ホストが止めている(全画面表示プラグインの起動中、D-202)。true にすると一時停止し、自動再生もしない。
  bool get hold => _hold;
  set hold(bool v) {
    if (_hold == v) return;
    _hold = v;
    if (v) pause();
    notifyListeners();
  }

  @override
  Future<void> toggle() async {
    final c = controller;
    if (c == null || !ready) return;
    if (c.value.isPlaying) {
      await c.pause();
    } else {
      await c.play();
    }
  }

  Future<void> play() async {
    if (ready && !_hold) await controller?.play();
  }

  Future<void> pause() async {
    if (ready) await controller?.pause();
  }

  /// ±秒(5 秒送り / 戻し)。
  Future<void> seekBy(int seconds) async {
    final c = controller;
    if (c == null || !ready) return;
    var to = c.value.position + Duration(seconds: seconds);
    if (to < Duration.zero) to = Duration.zero;
    if (c.value.duration > Duration.zero && to > c.value.duration) to = c.value.duration;
    await c.seekTo(to);
  }

  @override
  Future<void> seekTo(Duration d) async {
    if (ready) await controller?.seekTo(d);
  }

  Future<void> setSpeed(double v) async {
    speed = v;
    if (ready) await controller?.setPlaybackSpeed(v);
    notifyListeners();
  }

  void _dropLocal() {
    final f = _local;
    _local = null;
    if (f != null) f.parent.delete(recursive: true).catchError((_) => f.parent);
  }

  @override
  void dispose() {
    _disposed = true;
    controller?.removeListener(notifyListeners);
    controller?.dispose();
    _dropLocal();
    super.dispose();
  }
}

String fmtDuration(Duration d) {
  final s = d.inSeconds;
  final m = s ~/ 60;
  final h = m ~/ 60;
  final ss = (s % 60).toString().padLeft(2, '0');
  return h > 0 ? '$h:${(m % 60).toString().padLeft(2, '0')}:$ss' : '$m:$ss';
}

/// 動画の面(タップで再生 / 一時停止)。初期化前はサムネイル + くるくる、失敗は案内。
class RasqVideoView extends StatelessWidget {
  const RasqVideoView({super.key, required this.session, this.fit = BoxFit.contain, this.tapToggles = true, this.showTime = true});
  final VideoSession session;
  final BoxFit fit;

  /// 右下に再生位置を出すか (D-735)。
  final bool showTime;

  /// 面のタップで再生 / 一時停止するか(全画面ビューワーはタップを FOW の開き直しに使うので false、D-203)。
  final bool tapToggles;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final c = session.controller;
        if (session.error != null || c == null || !session.ready) {
          final thumb = session.item.thumbnailUrl;
          return Stack(alignment: Alignment.center, fit: StackFit.expand, children: [
            if (thumb != null) Image.network(webHtmlElementStrategy: rasqWebImageStrategy, thumb.toString(), fit: fit, errorBuilder: (_, _, _) => const SizedBox.shrink()),
            if (session.error == null)
              const Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)))
            else
              Center(child: Padding(padding: const EdgeInsets.all(RasqSpacing.page), child: Text(session.error!, key: const ValueKey('viewer.video.error'), style: const TextStyle(color: Colors.white70), textAlign: TextAlign.center))),
          ]);
        }
        final face = Stack(alignment: Alignment.center, fit: StackFit.expand, children: [
          Center(child: AspectRatio(aspectRatio: c.value.aspectRatio == 0 ? 16 / 9 : c.value.aspectRatio, child: VideoPlayer(c))),
          if (!c.value.isPlaying) const Icon(Icons.play_circle_fill, color: Colors.white70, size: 72),
          // 右下に「いま / 全体」(D-735、PlusEdit の見本と同じ)。
          if (showTime)
            Positioned(
              right: 8,
              bottom: 6,
              child: IgnorePointer(
                child: Text(
                  '${fmtDuration(session.position)}/${fmtDuration(session.duration)}',
                  key: const ValueKey('video.time'),
                  style: RasqTypography.caption.copyWith(color: Colors.white, fontWeight: FontWeight.w600, shadows: const [Shadow(color: Colors.black87, blurRadius: 4)]),
                ),
              ),
            ),
        ]);
        if (!tapToggles) return face;
        return GestureDetector(key: const ValueKey('viewer.video.toggle'), onTap: session.toggle, child: face);
      },
    );
  }
}

/// 再生の操作 (D-201 → D-202 の配置): **左にシークバー(+ 時間)、右に制御ボタン類**(5 秒戻し / 再生 /
/// 5 秒送り / 速度)。幅が [stackBelow] 未満の小画面環境ではボタン類を下の行へ回す。
class VideoControls extends StatelessWidget {
  const VideoControls({super.key, required this.session, this.light = false, this.stackBelow = 440});
  final VideoSession session;

  /// 明るい文字(暗い背景に直接置くとき)。false = テーマの onSurface。
  final bool light;

  /// この幅未満ならボタン類を下の行へ(小画面環境)。
  final double stackBelow;

  @override
  Widget build(BuildContext context) {
    final color = light ? Colors.white : Theme.of(context).colorScheme.onSurface;
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final enabled = session.ready && session.error == null;
        final total = session.duration;
        final pos = session.position;
        final slider = SliderTheme(
          data: SliderThemeData(trackHeight: 2, thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6), activeTrackColor: RasqColors.link, inactiveTrackColor: color.withValues(alpha: 0.3), thumbColor: RasqColors.link),
          child: Slider(
            key: const ValueKey('video.seek'),
            value: total.inMilliseconds == 0 ? 0 : (pos.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0),
            onChanged: enabled && total > Duration.zero ? (v) => session.seekTo(Duration(milliseconds: (total.inMilliseconds * v).round())) : null,
          ),
        );
        final time = Text('${fmtDuration(pos)} / ${fmtDuration(total)}', style: RasqTypography.caption.copyWith(color: color));
        final seek = Row(children: [Expanded(child: slider), Padding(padding: const EdgeInsets.only(right: RasqSpacing.sm), child: time)]);
        final buttons = Row(mainAxisSize: MainAxisSize.min, children: [
          RasqIconButton(key: const ValueKey('video.back5'), icon: Icons.replay_5, color: color, tooltip: context.l10n.mediaVideoBack5, onPressed: enabled ? () => session.seekBy(-5) : null),
          RasqIconButton(key: const ValueKey('video.play'), icon: session.playing ? Icons.pause_circle_filled : Icons.play_circle_fill, size: 32, color: color, tooltip: session.playing ? context.l10n.mediaVideoPause : context.l10n.mediaVideoPlay, onPressed: enabled ? session.toggle : null),
          RasqIconButton(key: const ValueKey('video.forward5'), icon: Icons.forward_5, color: color, tooltip: context.l10n.mediaVideoForward5, onPressed: enabled ? () => session.seekBy(5) : null),
          Builder(
            builder: (speedContext) => Tooltip(
              message: context.l10n.mediaVideoSpeed,
              child: InkWell(
                key: const ValueKey('video.speed'),
                // 速さの選択肢は、ボタンに付く FOW (D-659)。
                onTap: () async {
                  final s = await showFowMenu<double>(speedContext, id: 'video.speed', items: [for (final s in VideoSession.speeds) RasqDropdownItem('${s}x', s, checked: s == session.speed)]);
                  if (s != null) session.setSpeed(s);
                },
                child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6), child: Text('${session.speed}x', style: RasqTypography.bodySmall.copyWith(color: color, fontWeight: FontWeight.w600))),
              ),
            ),
          ),
        ]);
        return LayoutBuilder(
          key: const ValueKey('video.controls'),
          builder: (context, c) {
            if (c.maxWidth < stackBelow) {
              return Column(key: const ValueKey('video.controls.stacked'), mainAxisSize: MainAxisSize.min, children: [seek, buttons]);
            }
            return Row(key: const ValueKey('video.controls.row'), children: [Expanded(child: seek), buttons]);
          },
        );
      },
    );
  }
}

/// 動画 + 操作のブロック (D-201: インライン再生の FOW)。高さを揃え、動画の幅が枠の 1/2 未満(縦長)なら
/// 操作を右に、動画を左寄せに。
class VideoPlayerBlock extends StatelessWidget {
  const VideoPlayerBlock({super.key, required this.session, this.height = 240, this.compact = false, this.postButton});
  final VideoSession session;
  final double height;
  final bool compact;
  final Widget? postButton;

  @override
  Widget build(BuildContext context) {
    if (compact) return _PipPlayer(session: session, postButton: postButton);
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final ar = session.controller?.value.aspectRatio ?? 16 / 9;
        return LayoutBuilder(builder: (context, c) {
          final videoWidth = height * (ar == 0 ? 16 / 9 : ar);
          final narrow = videoWidth < c.maxWidth / 2;
          final video = SizedBox(height: height, width: narrow ? videoWidth : c.maxWidth, child: ColoredBox(color: Colors.black, child: RasqVideoView(session: session)));
          if (narrow) {
            return Row(key: const ValueKey('video.block.side'), crossAxisAlignment: CrossAxisAlignment.start, children: [
              video,
              const SizedBox(width: RasqSpacing.md),
              Expanded(child: SizedBox(height: height, child: Center(child: VideoControls(session: session)))),
            ]);
          }
          return Column(key: const ValueKey('video.block.below'), mainAxisSize: MainAxisSize.min, children: [video, VideoControls(session: session)]);
        });
      },
    );
  }
}

class _PipPlayer extends StatefulWidget {
  const _PipPlayer({required this.session, this.postButton});
  final VideoSession session;
  final Widget? postButton;
  @override
  State<_PipPlayer> createState() => _PipPlayerState();
}

class _PipPlayerState extends State<_PipPlayer> {
  Timer? _timer;
  bool _visible = true;
  bool _playing = false;
  bool _accessible = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final accessible = MediaQuery.accessibleNavigationOf(context);
    if (_accessible != accessible) {
      _accessible = accessible;
      _reveal();
    }
  }

  @override
  void initState() {
    super.initState();
    widget.session.addListener(_playback);
    WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _playback(); });
  }

  void _playback() {
    if (_playing == widget.session.playing) return;
    _playing = widget.session.playing;
    _reveal();
  }

  void _reveal() {
    _timer?.cancel();
    if (!_visible) setState(() => _visible = true);
    if (_playing && !_accessible) {
      _timer = Timer(const Duration(seconds: 3), () { if (mounted) setState(() => _visible = false); });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.session.removeListener(_playback);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
    final session = widget.session;
    return ColoredBox(color: Colors.black, child: ListenableBuilder(listenable: session, builder: (context, _) {
      final ar = session.controller?.value.aspectRatio ?? 16 / 9;
      final size = applyBoxFit(BoxFit.contain, Size(ar > 0 ? ar : 1, 1), box.biggest).destination;
      final side = (box.maxWidth - size.width) / 2 >= 56;
      final below = (box.maxHeight - size.height) / 2 >= 52;
      final buttons = [
        IconButton(color: Colors.white, tooltip: context.l10n.mediaVideoBack5, icon: const Icon(Icons.replay_5), onPressed: session.ready ? () => session.seekBy(-5) : null),
        IconButton(key: const ValueKey('video.play'), color: Colors.white, tooltip: session.playing ? context.l10n.mediaVideoPause : context.l10n.mediaVideoPlay,
            icon: Icon(session.playing ? Icons.pause : Icons.play_arrow), onPressed: session.ready ? session.toggle : null),
        IconButton(color: Colors.white, tooltip: context.l10n.mediaVideoForward5, icon: const Icon(Icons.forward_5), onPressed: session.ready ? () => session.seekBy(5) : null),
      ];
      return Stack(fit: StackFit.expand, children: [
        GestureDetector(behavior: HitTestBehavior.opaque, onTap: _reveal, child: RasqVideoView(session: session, tapToggles: false)),
        IgnorePointer(ignoring: !_visible, child: ExcludeSemantics(excluding: !_visible, child: AnimatedOpacity(
          key: const ValueKey('video.controls'),
          duration: const Duration(milliseconds: 180), opacity: _visible ? 1 : 0, child: Listener(
            onPointerDown: (_) => _reveal(),
            child: Stack(children: [
            Align(alignment: below ? Alignment.bottomCenter : side ? Alignment.centerRight : Alignment.center,
              child: Material(color: Colors.black54, borderRadius: BorderRadius.circular(24),
                child: FittedBox(fit: BoxFit.scaleDown, child: side && !below ? Column(mainAxisSize: MainAxisSize.min, children: buttons) : Row(mainAxisSize: MainAxisSize.min, children: buttons)))),
            if (widget.postButton != null) Align(alignment: Alignment.topLeft, child: widget.postButton),
            Align(alignment: Alignment.topRight, child: Builder(builder: (buttonContext) => TextButton(
              onPressed: !session.ready ? null : () async {
                final speed = await showFowMenu<double>(buttonContext, id: 'video.speed', items: [
                  for (final speed in VideoSession.speeds) RasqDropdownItem('${speed}x', speed, checked: speed == session.speed),
                ]);
                if (speed != null && mounted) session.setSpeed(speed);
              },
              child: Text('${session.speed}x', style: const TextStyle(color: Colors.white)),
            ))),
            if (session.ready && session.duration > Duration.zero && box.maxHeight > 130)
              Align(alignment: below ? Alignment.topCenter : Alignment.bottomCenter, child: FractionallySizedBox(widthFactor: 0.6,
                child: Slider(key: const ValueKey('video.seek'),
                  value: (session.position.inMilliseconds / session.duration.inMilliseconds).clamp(0, 1),
                  onChanged: (v) => session.seekTo(Duration(milliseconds: (session.duration.inMilliseconds * v).round())),
                ))),
          ])),
        ))),
      ]);
    }));
  });
}

const videoFowId = 'fow.video';

/// インライン再生の FOW (D-201): TL のタイルの再生バッジから(▶ を押したので再生して開く)。
/// 動画の下に投稿をインラインフレームの小表示で出す(「リアクションを表示」ページと同じ、D-203)。
/// タップでスレッド展開画面へ(FOW は閉じる)。
Future<void> showVideoFow(WidgetRef ref, MediaItem item, {Post? post, int? column}) => showVideoFowWith(ref.read(overlayManagerProvider), item, post: post, column: column);

/// [showVideoFow] の本体(ビューワーを閉じた後の PiP 遷移など、ref を使えない場面から、D-204)。
Future<void> showVideoFowWith(OverlayManager manager, MediaItem item, {Post? post, int? column, Duration? startAt}) async {
  if (NativeVideoPip.isMobile) {
    final ok = await NativeVideoPip.start(url: item.url, position: startAt ?? Duration.zero, speed: VideoPrefs.defaultSpeed);
    if (!ok) {
      await manager.showAlert(id: 'video.pip.unavailable', title: appL10n.mediaViewerPip,
        message: appL10n.settingsSectionsGuidePipUnavailable, confirmText: 'OK');
    }
    return;
  }
  if (manager.contains(videoFowId)) manager.close(videoFowId);
  final session = VideoSession(item, autoplay: true, startAt: startAt);
  try {
    await manager.showFow<void>(
      id: videoFowId,
      spec: FowSpec(title: appL10n.mediaVideoFowTitle, cancelText: appL10n.mediaVideoFowClose, initialHeightFactor: 0.6, maxHeightFactor: 0.9, columnIndex: column ?? 0),
      builder: (context, _) => VideoPlayerBlock(session: session, compact: true,
        postButton: post == null ? null : IconButton(
          key: const ValueKey('video.fow.post'), color: Colors.white, tooltip: post.author.displayName,
          icon: const Icon(Icons.open_in_new), onPressed: () { context.pushPost(post); manager.close(videoFowId); },
        ),
      ),
    );
  } finally {
    session.dispose();
  }
}
