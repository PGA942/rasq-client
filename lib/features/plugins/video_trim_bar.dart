import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:pro_image_editor/pro_image_editor.dart';

import '../../l10n/l10n.dart';

/// 全画面メディア編集の上のシークバー (D-943、2026-12-17 ユーザー指定)。pro_image_editor の帯の代わりに置く
/// (`VideoEditorWidgets.headerToolbar`)。
///
/// - **左端に再生 / 一時停止、右端にミュート**(前は帯の下の行にあり、ミュートは出していなかった)。
/// - 両端の**つまみは PlusEdit の帯のハンドルと同じ形**(白い角丸 12 幅 + 縦の握りの線、当たりは 24、D-714 / D-784)。
/// - 帯は PlusEdit の動画の帯と同じ青い枠(`0xFF4A7BD6`、角丸 6)。切り出しの外は暗く、白い線が再生位置。
/// - 帯の中ほどを横に動かすと、長さを保ったまま範囲ごと動く。帯を押すとその位置へ。
///
/// つまみを離したときは pro_image_editor の帯と同じく `onTrimSpanEnd` を呼ぶ(画面はそこで頭へ戻す)。
///
/// D-960 (2026-12-17 ユーザー指定「動画プレビュー内の再生ボタンをなくして少し小さく・範囲の判定より下に
/// 再生位置を動かす丸いハンドル」): 帯は動画の上に重ねず、下段バーの上に置く(画面側)。帯の下に
/// **再生位置の丸いハンドル**の段を足した(範囲を動かす当たりとは別の段。左右に動かすとその位置へ)。
class RasqVideoTrimBar extends StatefulWidget {
  const RasqVideoTrimBar({super.key, required this.controller, this.minTrim = const Duration(seconds: 1), this.onSeek});

  final ProVideoController controller;
  final Duration minTrim;

  /// 帯を押して動かした位置(再生器を動かす)。null なら押しても動かない。
  final ValueChanged<Duration>? onSeek;

  @override
  State<RasqVideoTrimBar> createState() => _RasqVideoTrimBarState();
}

/// PlusEdit の動画の帯の色 (D-784)。
const rasqTrimBarBlue = Color(0xFF4A7BD6);
const rasqTrimBarHeight = 48.0;
const _handleHit = 24.0;
const _handleWidth = 12.0;

/// キー: 左のつまみ / 右のつまみ / 再生 / ミュート / 帯。
const rasqTrimStartKey = ValueKey('media.pro.trim.start');
const rasqTrimEndKey = ValueKey('media.pro.trim.end');
const rasqTrimPlayKey = ValueKey('media.pro.trim.play');
const rasqTrimMuteKey = ValueKey('media.pro.trim.mute');
const rasqTrimBarKey = ValueKey('media.pro.trim.bar');
const rasqTrimSeekKey = ValueKey('media.pro.trim.seek');

/// 再生位置の丸いハンドルの段の高さと、丸の大きさ (D-960)。
const rasqTrimSeekLaneHeight = 26.0;
const _seekKnob = 16.0;

class _RasqVideoTrimBarState extends State<RasqVideoTrimBar> {
  ProVideoController get _c => widget.controller;
  int get _total => math.max(1, _c.videoDuration.inMicroseconds);
  double get _minFrac => (widget.minTrim.inMicroseconds / _total).clamp(0.0, 1.0);

  late double _start = _c.startTime.inMicroseconds / _total;
  late double _end = _c.endTime.inMicroseconds == 0 ? 1 : (_c.endTime.inMicroseconds / _total).clamp(0.0, 1.0);

  Duration _at(double f) => Duration(microseconds: (f * _total).round());

  void _apply() => _c.setTrimSpan(TrimDurationSpan(start: _at(_start), end: _at(_end)));

  void _done() => _c.callbacks.onTrimSpanEnd?.call(TrimDurationSpan(start: _at(_start), end: _at(_end)));

  void _dragStart(double dx, double width) {
    setState(() => _start = (_start + dx / width).clamp(0.0, _end - _minFrac));
    _apply();
  }

  void _dragEnd(double dx, double width) {
    setState(() => _end = (_end + dx / width).clamp(_start + _minFrac, 1.0));
    _apply();
  }

  void _dragBody(double dx, double width) {
    final span = _end - _start;
    var s = _start + dx / width;
    s = s.clamp(0.0, 1.0 - span);
    setState(() {
      _start = s;
      _end = s + span;
    });
    _apply();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    Widget round({required Key key, required IconData icon, required String tooltip, required VoidCallback onTap}) => Tooltip(
          message: tooltip,
          child: Material(
            key: key,
            color: Colors.black54,
            shape: const CircleBorder(),
            child: InkWell(customBorder: const CircleBorder(), onTap: onTap, child: SizedBox.square(dimension: 40, child: Icon(icon, color: Colors.white, size: 22))),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        ValueListenableBuilder<bool>(
          valueListenable: _c.isPlayingNotifier,
          builder: (_, playing, _) => round(key: rasqTrimPlayKey, icon: playing ? Icons.pause : Icons.play_arrow, tooltip: playing ? l.pluginsMediaPause : l.pluginsMediaPlay, onTap: _c.togglePlayState),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: SizedBox(
            height: rasqTrimBarHeight + rasqTrimSeekLaneHeight,
            child: LayoutBuilder(
              builder: (context, box) => Column(children: [
                SizedBox(height: rasqTrimBarHeight, child: _strip(box.maxWidth)),
                SizedBox(height: rasqTrimSeekLaneHeight, child: _seekLane(box.maxWidth)),
              ]),
            ),
          ),
        ),
        const SizedBox(width: 8),
        ValueListenableBuilder<bool>(
          valueListenable: _c.isMutedNotifier,
          builder: (_, muted, _) => round(key: rasqTrimMuteKey, icon: muted ? Icons.volume_off : Icons.volume_up, tooltip: muted ? l.pluginsMediaUnmute : l.pluginsMediaMute, onTap: () => _c.setMuteState(!muted)),
        ),
      ]),
    );
  }

  Widget _strip(double full) {
    // つまみの半分ぶん内側を帯にする(端でもつまめるように)。
    final width = math.max(1.0, full - _handleHit);
    final left = _handleHit / 2 + _start * width;
    final right = _handleHit / 2 + _end * width;
    return Stack(key: rasqTrimBarKey, clipBehavior: Clip.none, children: [
      // サムネイル
      Positioned(
        left: _handleHit / 2,
        right: _handleHit / 2,
        top: 0,
        bottom: 0,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: widget.onSeek == null ? null : (d) => widget.onSeek!(_at((d.localPosition.dx / width).clamp(0.0, 1.0))),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: ValueListenableBuilder<List<ImageProvider>?>(
              valueListenable: _c.thumbnailsNotifier,
              builder: (_, thumbs, _) => thumbs == null || thumbs.isEmpty
                  ? const ColoredBox(color: Color(0xFF2A2F3A))
                  : Row(children: [for (final t in thumbs) Expanded(child: Image(image: t, fit: BoxFit.cover, height: rasqTrimBarHeight, gaplessPlayback: true))]),
            ),
          ),
        ),
      ),
      // 切り出しの外は暗く。
      Positioned(left: _handleHit / 2, width: math.max(0, left - _handleHit / 2), top: 0, bottom: 0, child: const IgnorePointer(child: ColoredBox(color: Color.fromARGB(150, 0, 0, 0)))),
      Positioned(left: right, right: _handleHit / 2, top: 0, bottom: 0, child: const IgnorePointer(child: ColoredBox(color: Color.fromARGB(150, 0, 0, 0)))),
      // 選んだ範囲: 青い枠(PlusEdit の帯)。中ほどを横に動かすと範囲ごと動く。
      Positioned(
        left: left,
        width: math.max(0, right - left),
        top: 0,
        bottom: 0,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          dragStartBehavior: DragStartBehavior.down,
          onHorizontalDragUpdate: (d) => _dragBody(d.delta.dx, width),
          onHorizontalDragEnd: (_) => _done(),
          child: DecoratedBox(decoration: BoxDecoration(border: Border.all(color: rasqTrimBarBlue, width: 3), borderRadius: BorderRadius.circular(6))),
        ),
      ),
      // 再生位置
      ValueListenableBuilder<Duration>(
        valueListenable: _c.playTimeNotifier,
        builder: (_, t, _) {
          final x = _handleHit / 2 + (t.inMicroseconds / _total).clamp(0.0, 1.0) * width;
          return Positioned(left: x - 1, top: -3, bottom: -3, child: const IgnorePointer(child: SizedBox(width: 2, child: ColoredBox(color: Colors.white))));
        },
      ),
      Positioned(left: left - _handleHit / 2, top: 0, bottom: 0, child: _handle(rasqTrimStartKey, true, (dx) => _dragStart(dx, width))),
      Positioned(left: right - _handleHit / 2, top: 0, bottom: 0, child: _handle(rasqTrimEndKey, false, (dx) => _dragEnd(dx, width))),
    ]);
  }

  /// 帯の下の段: 再生位置の丸いハンドル (D-960)。押した所へ動かし、左右に動かすとその位置へ。
  Widget _seekLane(double full) {
    final width = math.max(1.0, full - _handleHit);
    void seekAt(double localX) => widget.onSeek?.call(_at(((localX - _handleHit / 2) / width).clamp(0.0, 1.0)));
    return GestureDetector(
      key: rasqTrimSeekKey,
      behavior: HitTestBehavior.opaque,
      dragStartBehavior: DragStartBehavior.down,
      onTapUp: widget.onSeek == null ? null : (d) => seekAt(d.localPosition.dx),
      onHorizontalDragStart: widget.onSeek == null ? null : (d) => seekAt(d.localPosition.dx),
      onHorizontalDragUpdate: widget.onSeek == null ? null : (d) => seekAt(d.localPosition.dx),
      child: ValueListenableBuilder<Duration>(
        valueListenable: _c.playTimeNotifier,
        builder: (_, t, _) {
          final x = _handleHit / 2 + (t.inMicroseconds / _total).clamp(0.0, 1.0) * width;
          return Stack(clipBehavior: Clip.none, children: [
            // 帯から丸までの細い線(再生位置の線の続き)。
            Positioned(left: x - 1, top: 0, height: rasqTrimSeekLaneHeight / 2, child: const SizedBox(width: 2, child: ColoredBox(color: Colors.white))),
            Positioned(
              left: x - _seekKnob / 2,
              top: (rasqTrimSeekLaneHeight - _seekKnob) / 2,
              child: Container(
                width: _seekKnob,
                height: _seekKnob,
                decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: rasqTrimBarBlue, width: 2), boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 3)]),
              ),
            ),
          ]);
        },
      ),
    );
  }

  /// PlusEdit の帯のハンドルと同じ形 (D-714): 白い角丸 12 幅 + 縦の握りの線。当たりは 24。
  Widget _handle(Key key, bool start, ValueChanged<double> onDx) => MouseRegion(
        cursor: SystemMouseCursors.resizeLeftRight,
        child: GestureDetector(
          key: key,
          behavior: HitTestBehavior.opaque,
          dragStartBehavior: DragStartBehavior.down,
          onHorizontalDragUpdate: (d) => onDx(d.delta.dx),
          onHorizontalDragEnd: (_) => _done(),
          child: SizedBox(
            width: _handleHit,
            child: Center(
              child: Container(
                width: _handleWidth,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.9), borderRadius: BorderRadius.circular(3)),
                child: Container(width: 2, height: 14, color: Colors.black54),
              ),
            ),
          ),
        ),
      );
}
