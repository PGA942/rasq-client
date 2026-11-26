import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart' as fs;
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pro_video_editor/pro_video_editor.dart' as pve;
import 'package:rasq_design/rasq_design.dart';
import 'package:video_player/video_player.dart';

import '../../../l10n/l10n.dart';
import '../../../shell/headers.dart' show RasqPageHeader;
import '../../plugins/media_plugin_panel.dart' show MediaEditResult;
import '../../plugins/pro_media_editor_screen.dart' show videoEditTempFile;
import 'exedit_model.dart';

/// ExEdit モードの画面 (D-713)。上 = 見本(いまの位置でいちばん上のレイヤーの動画)、中 = 道具(足す・再生・ぼかし・拡大)、
/// 下 = タイムライン(左にレイヤーの番号、上に秒の目盛り、オブジェクトは帯。押すと選ぶ、長押しして動かすと時間とレイヤーを
/// 移す、目盛りや空いた所を押すと再生位置)。選んだオブジェクトの効果は下のパネルで変える。「書き出す」で mp4 にして返す。
class ExEditScreen extends StatefulWidget {
  const ExEditScreen({super.key, this.bytes, this.name = 'video.mp4', this.project, this.preview});

  /// 最初の動画(コンポーザーの添付)。
  final Uint8List? bytes;
  final String name;

  /// テスト用: 最初から渡す中身(ファイルや端末の口を使わない)。
  final ExEditProject? project;

  /// テスト用: 見本の代わり。
  final Widget Function(BuildContext context, ExEditObject? top, Duration at)? preview;

  @override
  State<ExEditScreen> createState() => _ExEditScreenState();
}

class _ExEditScreenState extends State<ExEditScreen> {
  ExEditProject? _p;
  String? _selected;
  Duration _at = Duration.zero;
  double _pxPerSec = 60;
  bool _playing = false;
  Timer? _tick;
  String? _error;
  double? _progress;
  int _seq = 0;

  static const _rowH = 44.0;
  static const _labelW = 72.0;

  @override
  void initState() {
    super.initState();
    if (widget.project != null) {
      _p = widget.project;
    } else {
      unawaited(_open());
    }
  }

  String _newId() => 'o${DateTime.now().microsecondsSinceEpoch}-${_seq++}';

  Future<(String, Duration, Size?)> _materialize(Uint8List bytes, String name) async {
    final f = await videoEditTempFile(await getTemporaryDirectory(), name);
    await f.writeAsBytes(bytes, flush: true);
    try {
      final m = await pve.ProVideoEditor.instance.getMetadata(pve.EditorVideo.file(f.path));
      return (f.path, m.duration, m.resolution);
    } catch (_) {
      return (f.path, const Duration(seconds: 5), null);
    }
  }

  Future<void> _open() async {
    final bytes = widget.bytes;
    if (bytes == null) return;
    try {
      final (path, duration, size) = await _materialize(bytes, widget.name);
      if (!mounted) return;
      setState(() => _p = ExEditProject(
            canvas: size ?? const Size(1280, 720),
            objects: [ExEditObject(id: _newId(), kind: ExEditKind.video, layer: 0, start: Duration.zero, length: duration, path: path, name: widget.name, sourceLength: duration)],
          ));
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    for (final c in _players.values) {
      unawaited(c.dispose());
    }
    super.dispose();
  }

  // ── 見本 ────────────────────────────────────────────────────────

  final Map<String, VideoPlayerController> _players = {};

  /// いまの位置で見えている、いちばん上のレイヤーの動画。
  ExEditObject? _topAt(Duration at) {
    final p = _p;
    if (p == null) return null;
    final shown = [for (final o in p.objects) if (o.kind == ExEditKind.video && o.start <= at && at < o.end) o]..sort((a, b) => b.layer.compareTo(a.layer));
    return shown.firstOrNull;
  }

  Widget _preview(BuildContext context) {
    final top = _topAt(_at);
    if (widget.preview != null) return widget.preview!(context, top, _at);
    if (top == null || top.path == null) return const ColoredBox(color: Colors.black);
    final c = _players.putIfAbsent(top.path!, () => VideoPlayerController.file(File(top.path!))..initialize().then((_) => mounted ? setState(() {}) : null));
    if (c.value.isInitialized) unawaited(c.seekTo(_at - top.start + top.sourceIn));
    final w = _p!.canvas.width, h = _p!.canvas.height;
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: AspectRatio(
          aspectRatio: w / h,
          child: LayoutBuilder(builder: (context, box) {
            final rect = top.isTransformed ? Rect.fromLTWH(top.x * box.maxWidth, top.y * box.maxHeight, box.maxWidth * top.scale, box.maxHeight * top.scale) : Offset.zero & box.biggest;
            return Stack(children: [
              Positioned.fromRect(
                rect: rect,
                child: Opacity(opacity: top.opacity.clamp(0, 1).toDouble(), child: c.value.isInitialized ? VideoPlayer(c) : const SizedBox.shrink()),
              ),
            ]);
          }),
        ),
      ),
    );
  }

  void _togglePlay() {
    if (_playing) {
      _tick?.cancel();
      setState(() => _playing = false);
      return;
    }
    final end = _p?.duration ?? Duration.zero;
    if (_at >= end) _at = Duration.zero;
    setState(() => _playing = true);
    _tick = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted) return;
      final next = _at + const Duration(milliseconds: 100);
      if (next >= end) {
        _tick?.cancel();
        setState(() {
          _at = end;
          _playing = false;
        });
      } else {
        setState(() => _at = next);
      }
    });
  }

  // ── 足す ────────────────────────────────────────────────────────

  Future<void> _addMedia(ExEditKind kind) async {
    final p = _p;
    if (p == null) return;
    final file = await fs.openFile(acceptedTypeGroups: [
      kind == ExEditKind.video
          ? const fs.XTypeGroup(label: 'video', extensions: ['mp4', 'mov', 'm4v', 'webm'], mimeTypes: ['video/*'], uniformTypeIdentifiers: ['public.movie'])
          : const fs.XTypeGroup(label: 'audio', extensions: ['mp3', 'm4a', 'aac', 'wav', 'ogg', 'flac'], mimeTypes: ['audio/*'], uniformTypeIdentifiers: ['public.audio']),
    ]);
    if (file == null || !mounted) return;
    final (path, duration, _) = await _materialize(await file.readAsBytes(), file.name);
    if (!mounted) return;
    _addAt(ExEditObject(id: _newId(), kind: kind, layer: 0, start: _at, length: duration, path: path, name: file.name, sourceLength: duration));
  }

  void _addFilter() => _addAt(ExEditObject(id: _newId(), kind: ExEditKind.filter, layer: 0, start: _at, length: const Duration(seconds: 3), name: context.l10n.exEditFilter));

  /// 再生位置に、空いているいちばん下のレイヤーへ置く(フィルタは動画の上に効くよう、いちばん上の次から探す)。
  void _addAt(ExEditObject o) {
    final p = _p!;
    var layer = o.kind == ExEditKind.filter ? p.objects.fold(-1, (a, x) => math.max(a, x.layer)) + 1 : 0;
    while (!p.isFree(layer, o.start, o.length)) {
      layer++;
    }
    setState(() {
      _p = p.add(o.copyWith(layer: layer));
      _selected = o.id;
    });
  }

  // ── 書き出す ────────────────────────────────────────────────────

  Future<void> _export() async {
    final data = _p?.toRenderData(id: 'exedit-${DateTime.now().microsecondsSinceEpoch}');
    if (data == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.exEditNeedVideo)));
      return;
    }
    setState(() => _progress = 0);
    StreamSubscription<pve.ProgressModel>? sub;
    try {
      try {
        sub = data.progressStream.listen((e) => mounted ? setState(() => _progress = e.progress.clamp(0.0, 1.0)) : null, onError: (Object _) {});
      } catch (_) {}
      final bytes = await pve.ProVideoEditor.instance.renderVideo(data);
      if (!mounted) return;
      final n = widget.name;
      final dot = n.lastIndexOf('.');
      Navigator.of(context).pop(MediaEditResult(bytes: bytes, mimeType: 'video/mp4', name: '${dot > 0 ? n.substring(0, dot) : n}.mp4'));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.exEditExportFailed('$e'))));
    } finally {
      await sub?.cancel();
      if (mounted) setState(() => _progress = null);
    }
  }

  // ── 画面 ────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final p = _p;
    return Scaffold(
      appBar: RasqPageHeader(
        title: l.exEditTitle,
        showMore: false,
        actions: [
          TextButton(key: const ValueKey('exedit.export'), onPressed: p == null || _progress != null ? null : _export, child: Text(l.exEditExport)),
        ],
      ),
      body: _error != null
          ? RasqEmptyView(title: l.exEditOpenFailed, hint: _error)
          : p == null
              ? const RasqLoading()
              : Column(children: [
                  SizedBox(height: MediaQuery.sizeOf(context).height * 0.3, width: double.infinity, child: _preview(context)),
                  if (_progress != null) LinearProgressIndicator(value: _progress),
                  _toolbar(context, p),
                  const Divider(height: 1),
                  Expanded(child: _timeline(context, p)),
                  if (p.byId(_selected ?? '') case final o?) _panel(context, p, o),
                ]),
    );
  }

  Widget _toolbar(BuildContext context, ExEditProject p) {
    final l = context.l10n;
    String t(Duration d) => '${d.inMinutes}:${(d.inMilliseconds / 1000 % 60).toStringAsFixed(1).padLeft(4, '0')}';
    return SizedBox(
      height: 44,
      child: Row(children: [
        IconButton(key: const ValueKey('exedit.play'), icon: Icon(_playing ? Icons.pause : Icons.play_arrow), tooltip: l.exEditPlay, onPressed: _togglePlay),
        Text('${t(_at)} / ${t(p.duration)}', style: RasqTypography.caption),
        const Spacer(),
        IconButton(key: const ValueKey('exedit.addVideo'), icon: const Icon(Icons.movie_outlined), tooltip: l.exEditAddVideo, onPressed: () => _addMedia(ExEditKind.video)),
        IconButton(key: const ValueKey('exedit.addAudio'), icon: const Icon(Icons.music_note_outlined), tooltip: l.exEditAddAudio, onPressed: () => _addMedia(ExEditKind.audio)),
        IconButton(key: const ValueKey('exedit.addFilter'), icon: const Icon(Icons.tune), tooltip: l.exEditAddFilter, onPressed: _addFilter),
        PopupMenuButton<double>(
          key: const ValueKey('exedit.blur'),
          icon: Icon(Icons.blur_on, color: p.blur > 0 ? Theme.of(context).colorScheme.primary : null),
          tooltip: l.exEditSceneBlur,
          onSelected: (v) => setState(() => _p = p.copyWith(blur: v)),
          itemBuilder: (_) => [for (final v in const [0.0, 2.0, 5.0, 10.0]) CheckedPopupMenuItem(value: v, checked: p.blur == v, child: Text(v == 0 ? l.exEditBlurOff : '${v.toInt()}'))],
        ),
        IconButton(icon: const Icon(Icons.zoom_out), tooltip: l.exEditZoomOut, onPressed: () => setState(() => _pxPerSec = math.max(15, _pxPerSec / 1.5))),
        IconButton(icon: const Icon(Icons.zoom_in), tooltip: l.exEditZoomIn, onPressed: () => setState(() => _pxPerSec = math.min(400, _pxPerSec * 1.5))),
      ]),
    );
  }

  double _px(Duration d) => d.inMilliseconds / 1000 * _pxPerSec;
  Duration _time(double px) => Duration(milliseconds: (px / _pxPerSec * 1000).round());

  Offset? _dragFrom;
  ExEditObject? _dragObject;

  Widget _timeline(BuildContext context, ExEditProject p) {
    final scheme = Theme.of(context).colorScheme;
    final l = context.l10n;
    final width = math.max(_px(p.duration) + 240, MediaQuery.sizeOf(context).width);
    final rows = p.layerCount;
    return SingleChildScrollView(
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // レイヤーの番号(AviUtl と同じく 1 から)。
        SizedBox(
          width: _labelW,
          child: Column(children: [
            const SizedBox(height: 24),
            for (var i = 0; i < rows; i++)
              Container(
                height: _rowH,
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.only(left: 8),
                decoration: BoxDecoration(border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
                child: Text(l.exEditLayer(i + 1), style: RasqTypography.caption),
              ),
          ]),
        ),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: GestureDetector(
              key: const ValueKey('exedit.timeline'),
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => setState(() {
                _at = _time(d.localPosition.dx);
                _selected = null;
              }),
              child: SizedBox(
                width: width,
                height: 24 + rows * _rowH,
                child: Stack(children: [
                  // 目盛り(1 秒ごと)。
                  for (var s = 0; s * _pxPerSec < width; s += _pxPerSec < 30 ? 5 : 1)
                    Positioned(left: s * _pxPerSec, top: 0, child: Text('${s}s', style: RasqTypography.caption.copyWith(fontSize: 10, color: scheme.onSurfaceVariant))),
                  for (var i = 0; i < rows; i++)
                    Positioned(left: 0, right: 0, top: 24 + i * _rowH + _rowH - 1, child: Divider(height: 1, color: scheme.outlineVariant)),
                  for (final o in p.objects) _bar(context, p, o),
                  // 再生位置。
                  Positioned(left: _px(_at), top: 0, bottom: 0, child: Container(width: 2, color: scheme.error)),
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _bar(BuildContext context, ExEditProject p, ExEditObject o) {
    final scheme = Theme.of(context).colorScheme;
    final color = switch (o.kind) {
      ExEditKind.video => const Color(0xFF4A7BD6),
      ExEditKind.audio => const Color(0xFF3FA66B),
      ExEditKind.filter => const Color(0xFF8E5BD0),
    };
    final selected = o.id == _selected;
    return Positioned(
      left: _px(o.start),
      top: 24 + o.layer * _rowH + 4,
      width: math.max(12, _px(o.length)),
      height: _rowH - 8,
      child: GestureDetector(
        key: ValueKey('exedit.object.${o.id}'),
        onTap: () => setState(() => _selected = o.id),
        // 長押しして動かす: 横 = 時間、縦 = レイヤー。
        onLongPressStart: (d) => setState(() {
          _selected = o.id;
          _dragFrom = d.globalPosition;
          _dragObject = o;
        }),
        onLongPressMoveUpdate: (d) {
          final from = _dragFrom, base = _dragObject;
          if (from == null || base == null) return;
          final delta = d.globalPosition - from;
          setState(() => _p = _p!.move(o.id, start: base.start + _time(delta.dx), layer: base.layer + (delta.dy / _rowH).round()));
        },
        onLongPressEnd: (_) => setState(() {
          _dragFrom = null;
          _dragObject = null;
        }),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: color.withValues(alpha: o.kind == ExEditKind.video && o.audioSplit ? 0.6 : 0.85),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: selected ? scheme.onSurface : Colors.transparent, width: 2),
          ),
          child: Text(o.name.isEmpty ? o.kind.name : o.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12)),
        ),
      ),
    );
  }

  Widget _slider(String key, String label, double value, double min, double max, ValueChanged<double> onChanged) => Row(children: [
        SizedBox(width: 96, child: Text(label, style: RasqTypography.caption)),
        Expanded(child: Slider(key: ValueKey('exedit.$key'), value: value.clamp(min, max).toDouble(), min: min, max: max, onChanged: onChanged)),
        SizedBox(width: 44, child: Text(value.toStringAsFixed(2), style: RasqTypography.caption)),
      ]);

  /// 選んだオブジェクトの効果。
  Widget _panel(BuildContext context, ExEditProject p, ExEditObject o) {
    final l = context.l10n;
    void put(ExEditObject next) => setState(() => _p = p.replace(next));
    final maxLen = (o.sourceLength != null ? o.sourceLength! - o.sourceIn : const Duration(seconds: 60)).inMilliseconds / 1000;
    return Material(
      elevation: 4,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.32),
        child: ListView(key: const ValueKey('exedit.panel'), shrinkWrap: true, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), children: [
          Row(children: [
            Expanded(child: Text(o.name.isEmpty ? o.kind.name : o.name, style: RasqTypography.bodySmall.copyWith(fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis)),
            if (o.kind == ExEditKind.video && !o.audioSplit)
              TextButton.icon(key: const ValueKey('exedit.splitAudio'), icon: const Icon(Icons.call_split, size: 18), label: Text(l.exEditSplitAudio), onPressed: () => setState(() => _p = p.splitAudio(o.id, newId: _newId()))),
            IconButton(key: const ValueKey('exedit.delete'), icon: const Icon(Icons.delete_outline), tooltip: l.exEditDelete, onPressed: () => setState(() {
                  _p = p.remove(o.id);
                  _selected = null;
                })),
          ]),
          _slider('length', l.exEditLength, o.length.inMilliseconds / 1000, 0.1, math.max(0.1, maxLen), (v) {
            final len = Duration(milliseconds: (v * 1000).round());
            if (p.isFree(o.layer, o.start, len, except: o.id)) put(o.copyWith(length: len));
          }),
          if (o.kind != ExEditKind.filter && o.sourceLength != null)
            _slider('in', l.exEditSourceIn, o.sourceIn.inMilliseconds / 1000, 0, math.max(0.0, (o.sourceLength! - o.length).inMilliseconds / 1000), (v) => put(o.copyWith(sourceIn: Duration(milliseconds: (v * 1000).round())))),
          if (o.kind == ExEditKind.video) ...[
            _slider('opacity', l.exEditOpacity, o.opacity, 0, 1, (v) => put(o.copyWith(opacity: v))),
            _slider('scale', l.exEditScale, o.scale, 0.1, 2, (v) => put(o.copyWith(scale: v))),
            _slider('x', l.exEditX, o.x, -1, 1, (v) => put(o.copyWith(x: v))),
            _slider('y', l.exEditY, o.y, -1, 1, (v) => put(o.copyWith(y: v))),
            SwitchListTile(
              key: const ValueKey('exedit.chroma'),
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(l.exEditChromaKey, style: RasqTypography.caption),
              value: o.chromaKey != null,
              onChanged: (v) => put(v ? o.copyWith(chromaKey: const Color(0xFF00B140)) : o.copyWith(clearChromaKey: true)),
            ),
          ],
          if (o.kind == ExEditKind.audio || (o.kind == ExEditKind.video && !o.audioSplit)) _slider('volume', l.exEditVolume, o.volume, 0, 2, (v) => put(o.copyWith(volume: v))),
          if (o.kind == ExEditKind.filter) ...[
            _slider('brightness', l.exEditBrightness, o.brightness, -1, 1, (v) => put(o.copyWith(brightness: v))),
            _slider('contrast', l.exEditContrast, o.contrast, -1, 1, (v) => put(o.copyWith(contrast: v))),
            _slider('saturation', l.exEditSaturation, o.saturation, -1, 1, (v) => put(o.copyWith(saturation: v))),
          ],
        ]),
      ),
    );
  }
}
