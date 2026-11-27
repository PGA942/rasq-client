import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart' as fs;
import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pro_video_editor/pro_video_editor.dart' as pve;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:video_player/video_player.dart';

import '../../../app/providers.dart' show overlayManagerProvider;
import '../../../l10n/l10n.dart';
import '../../../shell/headers.dart' show RasqPageHeader;
import '../../plugins/media_plugin_panel.dart' show MediaEditResult;
import '../../plugins/slot_plugins.dart' show SlotPlugin, slotPluginsProvider;
import '../../plugins/pro_media_editor_screen.dart' show videoEditTempFile;
import 'exedit_effects.dart';
import 'exedit_export.dart';
import 'exedit_model.dart';
import 'exedit_plugins.dart';
import 'exedit_render.dart';

/// ExEdit を開くときに渡すもの(ルートの extra、D-728)。
class ExEditArgs {
  const ExEditArgs({required this.bytes, required this.name});
  final Uint8List bytes;
  final String name;
}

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

  /// 見本でのプラグインの変形 / 図形 (D-719): 0.1 秒ごとに聞き、届いたものを使う(効果の中身が変われば聞き直す)。
  final Map<String, Object?> _pluginCache = {};
  final Set<String> _pluginPending = {};

  T? _pluginValue<T>(ExEditEffect e, Future<T?> Function() fetch) {
    final key = '${identityHashCode(e)}@${_at.inMilliseconds ~/ 100}';
    if (_pluginCache.containsKey(key)) return _pluginCache[key] as T?;
    if (_pluginPending.add(key)) {
      unawaited(fetch().then((v) {
        _pluginPending.remove(key);
        if (_pluginCache.length > 400) _pluginCache.remove(_pluginCache.keys.first);
        _pluginCache[key] = v;
        if (mounted) setState(() {});
      }, onError: (Object _) => _pluginPending.remove(key)));
    }
    // まだ届いていなければ、いちばん近い前のもの。
    final prefix = '${identityHashCode(e)}@';
    final older = _pluginCache.entries.where((x) => x.key.startsWith(prefix)).lastOrNull;
    return older?.value as T?;
  }


  /// フレームの道の fps(30 / 60、D-717)。
  int _fps = 30;

  /// プラグインに頼む口((B) 画面効果、D-718)。
  ExEditPluginHooks? _hooks;

  /// 組み込みのシェーダー(D-716、読めたら見本に効く)。
  ExEditShaders? _shaders;

  /// 効果の宣言(組み込み + プラグイン、D-718)とプラグインのカーブ。
  List<ExEditEffectSpec> get _specs => [...exEditBuiltinEffects, ..._pluginSpecs];
  List<ExEditEffectSpec> _pluginSpecs = const [];
  Map<String, List<double>> _curves = const {};
  ExEditEffectSpec? _specOf(String id) => _specs.where((x) => x.id == id).firstOrNull;

  /// 中身が変わった印(オブジェクトの FOW が描き直すため、D-714)。
  final _rev = ValueNotifier<int>(0);

  void _set(ExEditProject p) {
    setState(() => _p = p);
    _rev.value++;
  }

  static const _rowH = 44.0;
  static const _labelW = 72.0;

  @override
  void initState() {
    super.initState();
    unawaited(ExEditShaders.load().then((s) => mounted ? setState(() => _shaders = s) : null));
    // 動いているプラグインの ExE の効果とカーブ (D-718)。
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_loadPlugins()));
    if (widget.project != null) {
      _p = widget.project;
    } else {
      unawaited(_open());
    }
  }

  Future<void> _loadPlugins() async {
    if (!mounted) return;
    final List<SlotPlugin> plugins;
    try {
      // `exedit` のスロットを宣言したものだけ(見守りの許可も通す、forSlot)。
      plugins = [for (final p in ProviderScope.containerOf(context, listen: false).read(slotPluginsProvider.notifier).forSlot('exedit')) if (p.manifest.exedit.isNotEmpty) p];
    } catch (_) {
      return; // テストなど、プラグインの入れ物が無い。
    }
    if (plugins.isEmpty) return;
    final curves = await loadExEditCurves(plugins);
    if (!mounted) return;
    setState(() {
      _pluginSpecs = [for (final p in plugins) ...exEditSpecsOf(p.manifest.id, p.manifest.exedit)];
      _curves = curves;
      _hooks = SlotExEditHooks(plugins);
    });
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
    _rev.dispose();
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
    final p = _p!;
    final w = p.canvas.width, h = p.canvas.height;
    // 見えているオブジェクトを、レイヤーの順に重ねる(動画 / 図形)。効果はウィジェットで包む (D-716)。
    final shown = [
      for (final o in p.objects)
        if ((o.kind == ExEditKind.video || o.kind == ExEditKind.shape) && o.start <= _at && _at < o.end) o,
    ]..sort((a, b) => a.layer.compareTo(b.layer));
    Widget stage = LayoutBuilder(builder: (context, box) {
      return Stack(children: [
        for (final o in shown)
          () {
            final rect = o.isTransformed ? Rect.fromLTWH(o.x * box.maxWidth, o.y * box.maxHeight, box.maxWidth * o.scale, box.maxHeight * o.scale) : Offset.zero & box.biggest;
            Widget face;
            if (o.kind == ExEditKind.video) {
              final c = _players.putIfAbsent(o.path!, () => VideoPlayerController.file(File(o.path!))..initialize().then((_) => mounted ? setState(() {}) : null));
              if (c.value.isInitialized) unawaited(c.seekTo(exEditSourceTime(o, _at)));
              face = c.value.isInitialized ? VideoPlayer(c) : const SizedBox.shrink();
            } else {
              final se = exEditShapeEffect(o, _specOf);
              final ops = se != null && se.$2.pluginId != null && _hooks != null
                  ? _pluginValue<List<ExEditDrawOp>>(se.$1, () => _hooks!.shape(se.$2, rect.size, se.$1.valuesAt(o.progressAt(_at), se.$2, curves: _curves), _at.inMilliseconds / 1000))
                  : null;
              face = CustomPaint(painter: ExEditShapePainter(o, _at, _specOf, curves: _curves, pluginOps: ops), size: rect.size);
            }
            return Positioned.fromRect(
              key: ValueKey('exedit.preview.${o.id}'),
              rect: rect,
              child: Opacity(
                opacity: o.opacity.clamp(0, 1).toDouble(),
                child: ExEditEffectsPreview(
                  effects: p.effectsFor(o, _at),
                  size: rect.size,
                  at: _at,
                  specOf: _specOf,
                  shaders: _shaders,
                  curves: _curves,
                  pluginMatrix: _hooks == null
                      ? null
                      : (e) {
                          final spec = _specOf(e.spec);
                          if (spec == null) return null;
                          final owner = p.objects.where((x) => x.effects.contains(e)).firstOrNull ?? o;
                          return _pluginValue<Matrix4>(e, () => _hooks!.transform(spec, rect.size, e.valuesAt(owner.progressAt(_at), spec, curves: _curves), _at.inMilliseconds / 1000));
                        },
                  child: face,
                ),
              ),
            );
          }(),
      ]);
    });
    for (final f in p.objects) {
      if (f.kind == ExEditKind.filter && f.start <= _at && _at < f.end) {
        stage = ColorFiltered(colorFilter: ColorFilter.matrix(exEditColorMatrix(brightness: f.brightness, contrast: f.contrast, saturation: f.saturation)), child: stage);
      }
    }
    if (p.blur > 0) stage = ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: p.blur, sigmaY: p.blur), child: stage);
    return ColoredBox(color: Colors.black, child: Center(child: AspectRatio(aspectRatio: w / h, child: ClipRect(child: stage))));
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

  /// 図形 (D-716): 中身は扇形から(配下の図形の効果で描く)。
  void _addShape() => _addAt(ExEditObject(
        id: _newId(),
        kind: ExEditKind.shape,
        layer: 0,
        start: _at,
        length: const Duration(seconds: 3),
        name: context.l10n.exEditShape,
        effects: [ExEditEffect(id: _newId(), spec: 'fan')],
      ));

  /// グループ (D-715): 下の 3 レイヤーに配下の効果をまとめてかける(効果は FOW で足す)。
  void _addGroup() => _addAt(ExEditObject(id: _newId(), kind: ExEditKind.group, layer: 0, start: _at, length: const Duration(seconds: 3), name: context.l10n.exEditGroup, groupLayers: 3));

  /// 再生位置に、空いているいちばん下のレイヤーへ置く(フィルタは動画の上に効くよう、いちばん上の次から探す)。
  void _addAt(ExEditObject o) {
    final p = _p!;
    var layer = o.kind == ExEditKind.filter ? p.objects.fold(-1, (a, x) => math.max(a, x.layer)) + 1 : 0;
    // グループは下のレイヤーにかけるので、いちばん上(番号の小さい側)の空いた所へ。
    if (o.kind == ExEditKind.group) layer = 0;
    while (!p.isFree(layer, o.start, o.length)) {
      layer++;
    }
    _set(p.add(o.copyWith(layer: layer)));
    setState(() => _selected = o.id);
  }

  // ── 書き出す ────────────────────────────────────────────────────

  Future<void> _export() async {
    final p = _p;
    if (p == null) return;
    final stamp = DateTime.now().microsecondsSinceEpoch;
    // 再生速度を変えたオブジェクト (D-714): 合成の前に、その速さで書き出し直した素材を作る(合成は速さを変えられない)。
    final rendered = <String, String>{};
    final jobs = p.speedJobs(idPrefix: 'exedit-speed-$stamp');
    if (jobs.isNotEmpty) {
      setState(() => _progress = null);
      try {
        final dir = await getTemporaryDirectory();
        for (final e in jobs.entries) {
          final bytes = await pve.ProVideoEditor.instance.renderVideo(e.value);
          final f = await videoEditTempFile(dir, 'speed-$stamp-${rendered.length}.mp4');
          await f.writeAsBytes(bytes, flush: true);
          rendered[e.key] = f.path;
        }
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.exEditExportFailed('$e'))));
        return;
      }
      if (!mounted) return;
    }
    // 効果・図形・グループがあればフレームの道 (D-717)。
    if (p.needsFrameRender) {
      if (exEditLimitError(p) != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.exEditTooLong)));
        return;
      }
      setState(() => _progress = 0);
      try {
        final file = await exportExEditFrames(
          project: p,
          workDir: await getTemporaryDirectory(),
          specOf: _specOf,
          fps: _fps,
          shaders: _shaders,
          hooks: _hooks,
          curves: _curves,
          speedRendered: rendered,
          onProgress: (v) => mounted ? setState(() => _progress = v) : null,
        );
        final bytes = await file.readAsBytes();
        unawaited(file.delete().then((_) {}, onError: (_) {}));
        if (!mounted) return;
        final n = widget.name;
        final dot = n.lastIndexOf('.');
        Navigator.of(context).pop(MediaEditResult(bytes: bytes, mimeType: 'video/mp4', name: '${dot > 0 ? n.substring(0, dot) : n}.mp4'));
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.exEditExportFailed('$e'))));
      } finally {
        if (mounted) setState(() => _progress = null);
      }
      return;
    }
    final data = p.toRenderData(id: 'exedit-$stamp', speedRendered: rendered);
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
                ]),
    );
  }

  /// 道具の種類 (D-733、ユーザー指定 2026-11-27「操作 UI のボタンをジャンルごとに分ける」): 素材 / オブジェクト / 画面 / 表示。
  String _toolGenre = 'media';

  static const _toolGenres = ['media', 'object', 'scene', 'view'];

  String _genreLabel(BuildContext context, String g) {
    final l = context.l10n;
    return switch (g) { 'object' => l.exEditGenreObject, 'scene' => l.exEditGenreScene, 'view' => l.exEditGenreView, _ => l.exEditGenreMedia };
  }

  static IconData _genreIcon(String g) => switch (g) { 'object' => Icons.category_outlined, 'scene' => Icons.wb_iridescent_outlined, 'view' => Icons.zoom_in, _ => Icons.perm_media_outlined };

  Future<void> _pickGenre(BuildContext buttonContext) async {
    final box = buttonContext.findRenderObject();
    if (box is! RenderBox || !box.attached) return;
    final manager = ProviderScope.containerOf(context, listen: false).read(overlayManagerProvider);
    final pick = await manager.showDropdown<String>(id: 'exedit.genre', anchor: box.localToGlobal(Offset.zero) & box.size, dense: true, items: [
      for (final g in _toolGenres) RasqDropdownItem(_genreLabel(context, g), g, checked: g == _toolGenre),
    ]);
    if (pick != null && mounted) setState(() => _toolGenre = pick);
  }

  Widget _toolbar(BuildContext context, ExEditProject p) {
    final l = context.l10n;
    String t(Duration d) => '${d.inMinutes}:${(d.inMilliseconds / 1000 % 60).toStringAsFixed(1).padLeft(4, '0')}';
    final tools = switch (_toolGenre) {
      'object' => [
          IconButton(key: const ValueKey('exedit.addFilter'), icon: const Icon(Icons.tune), tooltip: l.exEditAddFilter, onPressed: _addFilter),
          IconButton(key: const ValueKey('exedit.addShape'), icon: const Icon(Icons.pie_chart_outline), tooltip: l.exEditAddShape, onPressed: _addShape),
          IconButton(key: const ValueKey('exedit.addGroup'), icon: const Icon(Icons.layers_outlined), tooltip: l.exEditAddGroup, onPressed: _addGroup),
        ],
      'scene' => [
          PopupMenuButton<double>(
            key: const ValueKey('exedit.blur'),
            icon: Icon(Icons.blur_on, color: p.blur > 0 ? Theme.of(context).colorScheme.primary : null),
            tooltip: l.exEditSceneBlur,
            onSelected: (v) => _set(p.copyWith(blur: v)),
            itemBuilder: (_) => [for (final v in const [0.0, 2.0, 5.0, 10.0]) CheckedPopupMenuItem(value: v, checked: p.blur == v, child: Text(v == 0 ? l.exEditBlurOff : '${v.toInt()}'))],
          ),
          PopupMenuButton<int>(
            key: const ValueKey('exedit.fps'),
            tooltip: l.exEditFps,
            onSelected: (v) => setState(() => _fps = v),
            itemBuilder: (_) => [for (final v in const [24, 30, 60]) CheckedPopupMenuItem(value: v, checked: _fps == v, child: Text('$v fps'))],
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: Text('${_fps}fps', style: RasqTypography.caption)),
          ),
        ],
      'view' => [
          IconButton(key: const ValueKey('exedit.zoomOut'), icon: const Icon(Icons.zoom_out), tooltip: l.exEditZoomOut, onPressed: () => setState(() => _pxPerSec = math.max(15, _pxPerSec / 1.5))),
          IconButton(key: const ValueKey('exedit.zoomIn'), icon: const Icon(Icons.zoom_in), tooltip: l.exEditZoomIn, onPressed: () => setState(() => _pxPerSec = math.min(400, _pxPerSec * 1.5))),
        ],
      _ => [
          IconButton(key: const ValueKey('exedit.addVideo'), icon: const Icon(Icons.movie_outlined), tooltip: l.exEditAddVideo, onPressed: () => _addMedia(ExEditKind.video)),
          IconButton(key: const ValueKey('exedit.addAudio'), icon: const Icon(Icons.music_note_outlined), tooltip: l.exEditAddAudio, onPressed: () => _addMedia(ExEditKind.audio)),
        ],
    };
    return SizedBox(
      height: 44,
      child: Row(children: [
        IconButton(key: const ValueKey('exedit.play'), icon: Icon(_playing ? Icons.pause : Icons.play_arrow), tooltip: l.exEditPlay, onPressed: _togglePlay),
        Text('${t(_at)} / ${t(p.duration)}', style: RasqTypography.caption),
        const SizedBox(width: 8),
        // 道具の種類を選ぶ(押すとメニュー)。
        Builder(
          builder: (bctx) => TextButton.icon(
            key: const ValueKey('exedit.genre'),
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 6)),
            onPressed: () => _pickGenre(bctx),
            icon: Icon(_genreIcon(_toolGenre), size: 18),
            label: Row(mainAxisSize: MainAxisSize.min, children: [Text(_genreLabel(context, _toolGenre), style: RasqTypography.caption), const Icon(Icons.arrow_drop_down, size: 16)]),
          ),
        ),
        // その種類の道具(狭い画面でも全部出せるよう横に送れる)。
        Expanded(child: SingleChildScrollView(key: ValueKey('exedit.tools.$_toolGenre'), scrollDirection: Axis.horizontal, reverse: true, child: Row(children: tools))),
      ]),
    );
  }

  double _px(Duration d) => d.inMilliseconds / 1000 * _pxPerSec;
  Duration _time(double px) => Duration(milliseconds: (px / _pxPerSec * 1000).round());

  /// 再生位置にする時刻(0 〜 全体の長さ)。
  Duration _seekTo(double px) {
    final t = _time(math.max(0, px));
    final end = _p?.duration ?? Duration.zero;
    return t > end ? end : t;
  }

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
              // 空いた所を押すと再生位置 (D-728): 指を離したときだけ(帯の長押し・ハンドルのドラッグでは動かさない)。
              onTapUp: (d) => setState(() {
                _at = _seekTo(d.localPosition.dx);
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
                  // 目盛りの帯 (D-728): 押す / なぞると再生位置(ここだけは帯より先に取る)。
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: 24,
                    child: GestureDetector(
                      key: const ValueKey('exedit.ruler'),
                      behavior: HitTestBehavior.opaque,
                      dragStartBehavior: DragStartBehavior.down,
                      onTapDown: (d) => setState(() => _at = _seekTo(d.localPosition.dx)),
                      onHorizontalDragUpdate: (d) => setState(() => _at = _seekTo(d.localPosition.dx)),
                    ),
                  ),
                  for (final o in p.objects) _bar(context, p, o),
                  // 再生位置 (D-728): 線は押せない(下の帯やハンドルを押せるように)。頭のつまみは目盛りの帯の中。
                  Positioned(
                    left: _px(_at) - 6,
                    top: 0,
                    bottom: 0,
                    child: IgnorePointer(
                      key: const ValueKey('exedit.playhead'),
                      child: SizedBox(
                        width: 14,
                        child: Column(children: [
                          CustomPaint(size: const Size(14, 10), painter: _PlayheadKnob(scheme.error)),
                          Expanded(child: Container(width: 2, color: scheme.error)),
                        ]),
                      ),
                    ),
                  ),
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
      ExEditKind.shape => const Color(0xFFD08A2E),
      ExEditKind.group => const Color(0xFF6B7280),
    };
    final selected = o.id == _selected;
    return Positioned(
      left: _px(o.start),
      top: 24 + o.layer * _rowH + 4,
      width: math.max(12, _px(o.length)),
      height: _rowH - 8,
      child: Builder(builder: (barContext) => GestureDetector(
        key: ValueKey('exedit.object.${o.id}'),
        // 押すと選び、効果の FOW をこの帯から出す (D-714)。
        onTap: () {
          setState(() => _selected = o.id);
          unawaited(_openPanel(o.id));
        },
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
          _set(_p!.move(o.id, start: base.start + _time(delta.dx), layer: base.layer + (delta.dy / _rowH).round()));
        },
        onLongPressEnd: (_) => setState(() {
          _dragFrom = null;
          _dragObject = null;
        }),
        child: Container(
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: color.withValues(alpha: o.kind == ExEditKind.video && o.audioSplit ? 0.6 : 0.85),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: selected ? scheme.onSurface : Colors.transparent, width: 2),
          ),
          child: Stack(children: [
            Positioned.fill(left: selected ? 14 : 6, right: selected ? 14 : 6, child: Align(alignment: Alignment.centerLeft, child: Text(o.name.isEmpty ? o.kind.name : o.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12)))),
            // 両端のハンドル (D-714): 選んだ帯の左右をつまんで、始まり(素材の開始も)/ 長さを変える。
            if (selected) ...[
              Positioned(left: 0, top: 0, bottom: 0, child: _handle('exedit.handle.start.${o.id}', (dx) => _set(_p!.trimStart(o.id, _time(dx))))),
              Positioned(right: 0, top: 0, bottom: 0, child: _handle('exedit.handle.end.${o.id}', (dx) => _set(_p!.trimEnd(o.id, _time(dx))))),
            ],
          ]),
        ),
      )),
    );
  }

  Widget _handle(String key, ValueChanged<double> onDx) => GestureDetector(
        key: ValueKey(key),
        behavior: HitTestBehavior.opaque,
        // 指を置いた所から数える(動き出しの遊びのぶんも帯の端が付いてくる)。
        dragStartBehavior: DragStartBehavior.down,
        onHorizontalDragUpdate: (d) => onDx(d.delta.dx),
        child: Container(
          width: 12,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.9), borderRadius: BorderRadius.circular(3)),
          child: Container(width: 2, height: 14, color: Colors.black54),
        ),
      );

  /// 開いているオブジェクトの FOW のオブジェクト(帯を押し直すと中身だけ替える、D-728)。
  String? _panelId;

  /// 効果のノードで、パラメーターを開いているもの。
  String? _openEffect;

  /// オブジェクトの FOW (D-714 → D-728、ユーザー指定 2026-11-27「フッターから編集画面に被さって出てくる」):
  /// 下から出る FOW。動かすとすぐ効き、「キャンセル」= 開いたときに戻す / 「OK」= そのまま(FOW の作法)。
  /// 分離・削除は押した時点で確定して閉じる。開いたまま別の帯を押すと、その帯の中身に替わる(戻す先は最初に開いたとき)。
  Future<void> _openPanel(String id) async {
    final manager = ProviderScope.containerOf(context, listen: false).read(overlayManagerProvider);
    if (_panelId != null && manager.contains('exedit.object')) {
      setState(() {
        _panelId = id;
        _openEffect = _p?.byId(id)?.effects.firstOrNull?.id;
      });
      _rev.value++;
      return;
    }
    final l = context.l10n;
    final before = _p;
    var committed = false;
    setState(() {
      _panelId = id;
      // 最初の効果は開いておく(図形の扇形など)。
      _openEffect = _p?.byId(id)?.effects.firstOrNull?.id;
    });
    final ok = await manager.showFow<bool>(
      id: 'exedit.object',
      spec: FowSpec(title: l.exEditObjectPanel, cancelText: l.exEditCancel, confirmText: l.exEditOk, confirmMode: FowConfirmMode.confirm, initialHeightFactor: 0.5, maxWidth: 640),
      builder: (ctx, _) => ValueListenableBuilder<int>(
        valueListenable: _rev,
        builder: (ctx, _, _) {
          final p = _p, o = _panelId == null ? null : _p?.byId(_panelId!);
          if (p == null || o == null) return const SizedBox.shrink();
          return _panel(ctx, p, o, close: () {
            committed = true;
            manager.close('exedit.object');
          });
        },
      ),
    );
    if (!mounted) return;
    setState(() => _panelId = null);
    if (ok != true && !committed && before != null) _set(before);
  }

  Widget _slider(String key, String label, double value, double min, double max, ValueChanged<double> onChanged) => Row(children: [
        SizedBox(width: 96, child: Text(label, style: RasqTypography.caption)),
        Expanded(child: Slider(key: ValueKey('exedit.$key'), value: value.clamp(min, max).toDouble(), min: min, max: max, onChanged: onChanged)),
        SizedBox(width: 44, child: Text(value.toStringAsFixed(2), style: RasqTypography.caption)),
      ]);

  /// 選んだオブジェクトの効果。
  Widget _panel(BuildContext context, ExEditProject p, ExEditObject o, {required VoidCallback close}) {
    final l = context.l10n;
    void put(ExEditObject next) => _set(p.replace(next));
    final maxLen = (o.sourceLength != null ? Duration(microseconds: ((o.sourceLength! - o.sourceIn).inMicroseconds / o.speed).floor()) : const Duration(seconds: 60)).inMilliseconds / 1000;
    return Material(
      type: MaterialType.transparency,
      child: ListView(key: const ValueKey('exedit.panel'), padding: const EdgeInsets.fromLTRB(12, 4, 12, 24), children: [
          Row(children: [
            Expanded(child: Text(o.name.isEmpty ? o.kind.name : o.name, style: RasqTypography.bodySmall.copyWith(fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis)),
            if (o.kind == ExEditKind.video && !o.audioSplit)
              TextButton.icon(key: const ValueKey('exedit.splitAudio'), icon: const Icon(Icons.call_split, size: 18), label: Text(l.exEditSplitAudio), onPressed: () {
                _set(p.splitAudio(o.id, newId: _newId()));
                close();
              }),
            IconButton(key: const ValueKey('exedit.delete'), icon: const Icon(Icons.delete_outline), tooltip: l.exEditDelete, onPressed: () {
              _set(p.remove(o.id));
              setState(() => _selected = null);
              close();
            }),
          ]),
          _slider('length', l.exEditLength, o.length.inMilliseconds / 1000, 0.1, math.max(0.1, maxLen), (v) {
            final len = Duration(milliseconds: (v * 1000).round());
            if (p.isFree(o.layer, o.start, len, except: o.id)) put(o.copyWith(length: len));
          }),
          if (o.kind != ExEditKind.filter && o.sourceLength != null)
            _slider('in', l.exEditSourceIn, o.sourceIn.inMilliseconds / 1000, 0, math.max(0.0, (o.sourceLength! - o.sourceSpan).inMilliseconds / 1000), (v) => put(o.copyWith(sourceIn: Duration(milliseconds: (v * 1000).round())))),
          // 再生速度 (D-714)。分離した相手(動画 ⇄ 音声)も同じ速さに。
          if (o.canChangeSpeed)
            _slider('speed', l.exEditSpeed, o.speed, 0.25, 4, (v) {
              var next = p.setSpeed(o.id, v);
              if (o.linkId != null) next = next.setSpeed(o.linkId!, v);
              _set(next);
            }),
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
          if (o.kind == ExEditKind.shape) ...[
            _slider('opacity', l.exEditOpacity, o.opacity, 0, 1, (v) => put(o.copyWith(opacity: v))),
          ],
          if (o.kind == ExEditKind.group)
            _slider('groupLayers', l.exEditGroupLayers, o.groupLayers.toDouble(), 1, 10, (v) => put(o.copyWith(groupLayers: v.round()))),
          if (o.kind == ExEditKind.video || o.kind == ExEditKind.shape || o.kind == ExEditKind.group) ..._effectsSection(context, p, o, put),
        ]),
    );
  }

  /// 変化のしかたの名前。
  String _curveLabel(BuildContext context, String c) {
    final l = context.l10n;
    return switch (c) {
      'linear' => l.exEditCurveLinear,
      'accel' => l.exEditCurveAccel,
      'decel' => l.exEditCurveDecel,
      'easeIn' => l.exEditCurveEaseIn,
      'easeOut' => l.exEditCurveEaseOut,
      'easeInOut' => l.exEditCurveEaseInOut,
      _ => c.split('/').last,
    };
  }

  static IconData _effectIcon(ExEditEffectSpec? sp) => switch (sp?.kind) {
        ExEditEffectKind.transform => Icons.open_with,
        ExEditEffectKind.shape => Icons.category_outlined,
        _ => Icons.auto_awesome_outlined,
      };

  /// 数の見せ方(整数のパラメーターは整数、大きい数は小数を落とす、末尾の 0 は書かない)。
  static String _fmt(ExEditParamSpec ps, double v) {
    if (ps.integer || v.abs() >= 100) return '${v.round()}';
    final t = v.toStringAsFixed(2);
    return t.contains('.') ? t.replaceFirst(RegExp(r'\.?0+$'), '') : t;
  }

  /// いまの中身で、オブジェクト [objectId] の効果 [effectId] のパラメーター [name] を変える(FOW を重ねても古い中身を使わない)。
  void _editParam(String objectId, String effectId, ExEditParamSpec ps, ExEditParam Function(ExEditParam cur) f) {
    final p = _p, o = _p?.byId(objectId);
    final e = o?.effects.where((x) => x.id == effectId).firstOrNull;
    if (p == null || o == null || e == null) return;
    _set(p.replace(o.withEffect(e.withParam(ps.name, f(e.params[ps.name] ?? ExEditParam(ps.value))))));
  }

  ExEditParam? _paramOf(String objectId, String effectId, ExEditParamSpec ps) {
    final e = _p?.byId(objectId)?.effects.where((x) => x.id == effectId).firstOrNull;
    return e == null ? null : e.params[ps.name] ?? ExEditParam(ps.value);
  }

  /// 「効果を追加」の検索 FOW (D-731、ユーザー指定 2026-11-27): 名前で探す欄と種類の絞り込み、押すと足して閉じる。
  Future<void> _openEffectSearch(String objectId) async {
    final manager = ProviderScope.containerOf(context, listen: false).read(overlayManagerProvider);
    final l = context.l10n;
    final lang = Localizations.localeOf(context).languageCode;
    final kind = _p?.byId(objectId)?.kind;
    final allowed = {ExEditEffectKind.transform, ExEditEffectKind.pixel, if (kind == ExEditKind.shape) ExEditEffectKind.shape};
    final query = TextEditingController();
    var genre = 'all';
    try {
      final picked = await manager.showFow<String>(
        id: 'exedit.effectSearch',
        spec: FowSpec(title: l.exEditAddEffect, cancelText: l.exEditCancel, initialHeightFactor: 0.6, maxWidth: 640),
        builder: (ctx, handle) => StatefulBuilder(builder: (ctx, setLocal) {
          final q = query.text.trim().toLowerCase();
          final genres = <(String, String)>[
            ('all', l.exEditEffectAll),
            ('transform', l.exEditEffectKindTransform),
            ('pixel', l.exEditEffectKindPixel),
            if (allowed.contains(ExEditEffectKind.shape)) ('shape', l.exEditEffectKindShape),
            if (_pluginSpecs.isNotEmpty) ('plugin', l.exEditEffectKindPlugin),
          ];
          final hits = [
            for (final sp in _specs)
              if (allowed.contains(sp.kind) &&
                  (genre == 'all' || (genre == 'plugin' ? sp.pluginId != null : sp.kind.name == genre)) &&
                  (q.isEmpty || sp.labelFor(lang).toLowerCase().contains(q) || sp.id.toLowerCase().contains(q) || (sp.pluginId ?? '').toLowerCase().contains(q)))
                sp,
          ];
          return Material(
            type: MaterialType.transparency,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                child: TextField(
                  key: const ValueKey('exedit.effectSearch.input'),
                  controller: query,
                  onChanged: (_) => setLocal(() {}),
                  decoration: InputDecoration(hintText: l.exEditEffectSearchHint, prefixIcon: const Icon(Icons.search), isDense: true),
                ),
              ),
              SizedBox(
                height: 40,
                child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
                  for (final (id, label) in genres)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(key: ValueKey('exedit.effectSearch.genre.$id'), label: Text(label, style: RasqTypography.caption), selected: genre == id, onSelected: (_) => setLocal(() => genre = id)),
                    ),
                ]),
              ),
              Expanded(
                child: hits.isEmpty
                    ? Center(child: Text(l.exEditEffectNone, style: RasqTypography.caption))
                    : ListView(children: [
                        for (final sp in hits)
                          ListTile(
                            key: ValueKey('exedit.pick.${sp.id}'),
                            dense: true,
                            leading: Icon(_effectIcon(sp)),
                            title: Text(sp.labelFor(lang)),
                            subtitle: Text(sp.pluginId ?? switch (sp.kind) { ExEditEffectKind.transform => l.exEditEffectKindTransform, ExEditEffectKind.pixel => l.exEditEffectKindPixel, ExEditEffectKind.shape => l.exEditEffectKindShape }, style: RasqTypography.caption),
                            onTap: () => handle.close(result: sp.id),
                          ),
                      ]),
              ),
            ]),
          );
        }),
      );
      if (picked == null || !mounted) return;
      final p = _p, o = _p?.byId(objectId);
      if (p == null || o == null) return;
      final e = ExEditEffect(id: _newId(), spec: picked);
      _openEffect = e.id; // 足したものはパラメーターを開いておく
      _set(p.replace(o.copyWith(effects: [...o.effects, e])));
    } finally {
      query.dispose();
    }
  }

  /// 値の FOW (D-732、ユーザー指定 2026-11-27「数値の入力欄が追加された検索 FOW」): 区間 [segment] の始まり / 終わりの値と
  /// 区切りの位置を入れる欄、変化のしかたを探す欄と一覧、中間点の追加 / 削除。変化させないパラメーターなら値の欄だけ。
  /// 入れるとすぐ効き、キャンセル = 開いたときに戻す / OK = そのまま。
  Future<void> _openValueFow(String objectId, String effectId, ExEditParamSpec ps, int? segment) async {
    final manager = ProviderScope.containerOf(context, listen: false).read(overlayManagerProvider);
    final l = context.l10n;
    final lang = Localizations.localeOf(context).languageCode;
    final before = _p;
    final query = TextEditingController();
    var seg = segment;
    final from = TextEditingController(), to = TextEditingController(), at = TextEditingController();
    void fill() {
      final cur = _paramOf(objectId, effectId, ps);
      if (cur == null) return;
      if (seg == null || !cur.animated) {
        from.text = _fmt(ps, cur.start);
        return;
      }
      final s = cur.segments[seg.clamp(0, cur.segments.length - 1)];
      from.text = _fmt(ps, s.from);
      to.text = _fmt(ps, s.to);
      at.text = (s.t1 * 100).toStringAsFixed(0);
    }

    double? num(String text) {
      final v = double.tryParse(text.trim());
      if (v == null) return null;
      final c = v.clamp(ps.min, ps.max).toDouble();
      return ps.integer ? c.roundToDouble() : c;
    }

    fill();
    try {
      final ok = await manager.showFow<bool>(
        id: 'exedit.value',
        spec: FowSpec(title: ps.labelFor(lang), cancelText: l.exEditCancel, confirmText: l.exEditOk, confirmMode: FowConfirmMode.confirm, initialHeightFactor: 0.6, maxWidth: 640),
        builder: (ctx, _) => ValueListenableBuilder<int>(
          valueListenable: _rev,
          builder: (ctx, _, _) => StatefulBuilder(builder: (ctx, setLocal) {
            final cur = _paramOf(objectId, effectId, ps);
            if (cur == null) return const SizedBox.shrink();
            final animated = seg != null && cur.animated;
            final segs = cur.segments;
            final i = animated ? seg.clamp(0, segs.length - 1) : 0;
            final s = segs[i];
            final isLast = i == segs.length - 1;
            Widget field(String key, String label, TextEditingController c, ValueChanged<String> onChanged) => Expanded(
                  child: TextField(
                    key: ValueKey('exedit.value.$key'),
                    controller: c,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                    onChanged: onChanged,
                    decoration: InputDecoration(labelText: label, isDense: true),
                  ),
                );
            final q = query.text.trim().toLowerCase();
            final curves = [
              for (final c in [...exEditBuiltinCurves, ..._curves.keys])
                if (q.isEmpty || c.toLowerCase().contains(q) || _curveLabel(ctx, c).toLowerCase().contains(q)) c,
            ];
            return Material(
              type: MaterialType.transparency,
              child: ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 24), children: [
                if (animated)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(l.exEditSegment(i + 1, segs.length, (s.t0 * 100).round(), (s.t1 * 100).round()), style: RasqTypography.caption.copyWith(fontWeight: FontWeight.w700)),
                  ),
                Text('${_fmt(ps, ps.min)} 〜 ${_fmt(ps, ps.max)}', style: RasqTypography.caption.copyWith(color: Theme.of(ctx).colorScheme.onSurfaceVariant)),
                Row(children: [
                  field('from', animated ? l.exEditFrom : l.exEditValue, from, (t) {
                    final v = num(t);
                    if (v == null) return;
                    _editParam(objectId, effectId, ps, (c) => animated ? c.withSegment(i, from: v) : c.copyWith(start: v, end: c.animated ? null : v));
                  }),
                  if (animated) ...[
                    const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Icon(Icons.arrow_forward, size: 18)),
                    field('to', l.exEditTo, to, (t) {
                      final v = num(t);
                      if (v != null) _editParam(objectId, effectId, ps, (c) => c.withSegment(i, to: v));
                    }),
                  ],
                ]),
                if (animated && !isLast)
                  Row(children: [
                    field('at', l.exEditBoundary, at, (t) {
                      final v = double.tryParse(t.trim());
                      if (v != null) _editParam(objectId, effectId, ps, (c) => c.withBoundary(i, v / 100));
                    }),
                  ]),
                if (animated) ...[
                  const SizedBox(height: 8),
                  Wrap(spacing: 6, runSpacing: 4, children: [
                    ActionChip(
                      key: const ValueKey('exedit.value.split'),
                      avatar: const Icon(Icons.add, size: 16),
                      label: Text(l.exEditSplitSegment, style: RasqTypography.caption),
                      onPressed: () {
                        _editParam(objectId, effectId, ps, (c) => c.splitSegment(i, curves: _curves));
                        fill();
                      },
                    ),
                    if (!isLast)
                      ActionChip(
                        key: const ValueKey('exedit.value.removeMid'),
                        avatar: const Icon(Icons.remove, size: 16),
                        label: Text(l.exEditRemoveMid, style: RasqTypography.caption),
                        onPressed: () {
                          _editParam(objectId, effectId, ps, (c) => c.removeMid(i));
                          fill();
                        },
                      ),
                  ]),
                  const Divider(),
                  Text(l.exEditCurve, style: RasqTypography.caption.copyWith(fontWeight: FontWeight.w700)),
                  TextField(
                    key: const ValueKey('exedit.value.curveSearch'),
                    controller: query,
                    onChanged: (_) => setLocal(() {}),
                    decoration: InputDecoration(hintText: l.exEditCurveSearchHint, prefixIcon: const Icon(Icons.search), isDense: true),
                  ),
                  for (final c in curves)
                    ListTile(
                      key: ValueKey('exedit.curve.$c'),
                      dense: true,
                      title: Text(_curveLabel(ctx, c)),
                      subtitle: c.contains('/') ? Text(c, style: RasqTypography.caption) : null,
                      trailing: c == s.curve ? Icon(Icons.check, color: Theme.of(ctx).colorScheme.primary) : null,
                      onTap: () => _editParam(objectId, effectId, ps, (p) => p.withSegment(i, curve: c)),
                    ),
                ],
              ]),
            );
          }),
        ),
      );
      if (mounted && ok != true && before != null) _set(before);
    } finally {
      query.dispose();
      from.dispose();
      to.dispose();
      at.dispose();
    }
  }

  /// スライダーと、その横の値のボタン(D-732: 「{区間の始まり} → {区間の終わり}」、押すと値の FOW)。
  Widget _valueRow(String key, String label, double value, ExEditParamSpec ps, String buttonText, ValueChanged<double> onChanged, VoidCallback onButton) => Row(children: [
        SizedBox(width: 72, child: Text(label, style: RasqTypography.caption, maxLines: 2, overflow: TextOverflow.ellipsis)),
        Expanded(child: Slider(key: ValueKey('exedit.$key'), value: value.clamp(ps.min, ps.max).toDouble(), min: ps.min, max: ps.max, onChanged: onChanged)),
        OutlinedButton(
          key: ValueKey('exedit.$key.value'),
          style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 8), minimumSize: const Size(0, 30)),
          onPressed: onButton,
          child: Row(mainAxisSize: MainAxisSize.min, children: [Text(buttonText, style: RasqTypography.caption), const Icon(Icons.arrow_drop_down, size: 16)]),
        ),
      ]);

  /// 配下の効果 (D-715 → D-728、ユーザー指定 2026-11-27「FOW の最下の『効果を追加』から、簡略版の TL ノードのように繋げる」):
  /// オブジェクトのノード → 効果のノード(上から順にかかる)→ いちばん下の「効果を追加」(検索 FOW、D-731)。ノードを押すとパラメーターを開く。
  /// ノードの右に オン / オフ・上下の入れ替え・消す。
  List<Widget> _effectsSection(BuildContext context, ExEditProject p, ExEditObject o, void Function(ExEditObject) put) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final lang = Localizations.localeOf(context).languageCode;
    void move(ExEditEffect e, int by) {
      final list = [...o.effects];
      final i = list.indexWhere((x) => x.id == e.id);
      final j = i + by;
      if (i < 0 || j < 0 || j >= list.length) return;
      list[i] = list[j];
      list[j] = e;
      put(o.copyWith(effects: list));
    }

    // パラメーター (D-732): 変化させないなら値のスライダー 1 本。変化させるなら「始め」と、区間ごとのスライダー(区間の終わりの値)。
    // 値のボタンは「区間の始まり → 終わり」、押すと値の FOW(数の欄・変化のしかたの検索・中間点)。
    Widget params(ExEditEffect e, ExEditEffectSpec? sp) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final ps in sp?.params ?? const <ExEditParamSpec>[])
            () {
              final cur = e.params[ps.name] ?? ExEditParam(ps.value);
              void set(ExEditParam Function(ExEditParam) f) => _editParam(o.id, e.id, ps, f);
              double snap(double v) => ps.integer ? v.roundToDouble() : v;
              final base = 'param.${e.id}.${ps.name}';
              return Column(key: ValueKey('exedit.$base.block'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(child: Text(ps.labelFor(lang), style: RasqTypography.caption.copyWith(fontWeight: FontWeight.w700))),
                  if (cur.animated)
                    IconButton(
                      key: ValueKey('exedit.addMid.${e.id}.${ps.name}'),
                      icon: const Icon(Icons.add_circle_outline, size: 18),
                      tooltip: l.exEditAddMid,
                      visualDensity: VisualDensity.compact,
                      // 再生位置がこのオブジェクトの中ならそこに、外ならいちばん長い区間の真ん中に。
                      onPressed: () => set((c) {
                        final t = o.progressAt(_at);
                        final added = c.addMidAt(t, curves: _curves);
                        if (!identical(added, c)) return added;
                        final segs = c.segments;
                        final longest = segs.reduce((a, b) => (b.t1 - b.t0) > (a.t1 - a.t0) ? b : a);
                        return c.splitSegment(longest.index, curves: _curves);
                      }),
                    ),
                  // 変化させる(トランジション、D-715)。
                  IconButton(
                    key: ValueKey('exedit.animate.${e.id}.${ps.name}'),
                    icon: Icon(Icons.timeline, size: 18, color: cur.animated ? scheme.primary : null),
                    tooltip: l.exEditAnimate,
                    visualDensity: VisualDensity.compact,
                    onPressed: () => set((c) => c.copyWith(animated: !c.animated)),
                  ),
                ]),
                if (!cur.animated)
                  _valueRow(base, l.exEditValue, cur.start, ps, _fmt(ps, cur.start), (v) => set((c) => c.copyWith(start: snap(v), end: snap(v))), () => _openValueFow(o.id, e.id, ps, null))
                else ...[
                  _valueRow(base, l.exEditStart, cur.start, ps, _fmt(ps, cur.start), (v) => set((c) => c.copyWith(start: snap(v))), () => _openValueFow(o.id, e.id, ps, 0)),
                  for (final s in cur.segments)
                    _valueRow(
                      '$base.seg${s.index}',
                      cur.segments.length == 1 ? l.exEditEnd : l.exEditSegmentShort(s.index + 1),
                      s.to,
                      ps,
                      '${_fmt(ps, s.from)} → ${_fmt(ps, s.to)}',
                      (v) => set((c) => c.withSegment(s.index, to: snap(v))),
                      () => _openValueFow(o.id, e.id, ps, s.index),
                    ),
                ],
              ]);
            }(),
        ]);

    return [
      const Divider(),
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [
          Text(l.exEditEffects, style: RasqTypography.bodySmall.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(width: 8),
          Expanded(child: Text(l.exEditEffectsOrder, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant), maxLines: 1, overflow: TextOverflow.ellipsis)),
        ]),
      ),
      // いちばん上: このオブジェクト(出力だけのノード)。
      _ExEditNode(
        key: const ValueKey('exedit.node.source'),
        icon: switch (o.kind) { ExEditKind.shape => Icons.pie_chart_outline, ExEditKind.group => Icons.layers_outlined, _ => Icons.movie_outlined },
        title: o.name.isEmpty ? o.kind.name : o.name,
        subtitle: o.kind == ExEditKind.group ? l.exEditGroupLayers : null,
      ),
      for (final e in o.effects) ...[
        const _ExEditWire(),
        () {
          final sp = _specOf(e.spec);
          final i = o.effects.indexOf(e);
          final open = _openEffect == e.id;
          return _ExEditNode(
            key: ValueKey('exedit.effect.${e.id}'),
            icon: _effectIcon(sp),
            title: sp?.labelFor(lang) ?? e.spec,
            subtitle: sp?.pluginId,
            selected: open,
            dim: !e.enabled,
            onTap: () {
              _openEffect = open ? null : e.id;
              _rev.value++;
            },
            actions: [
              SizedBox(height: 28, child: FittedBox(child: Switch(key: ValueKey('exedit.effect.enabled.${e.id}'), value: e.enabled, onChanged: (v) => put(o.withEffect(e.copyWith(enabled: v)))))),
              _NodeAction(key: ValueKey('exedit.effect.up.${e.id}'), icon: Icons.arrow_upward, tooltip: l.exEditMoveUp, onPressed: i > 0 ? () => move(e, -1) : null),
              _NodeAction(key: ValueKey('exedit.effect.down.${e.id}'), icon: Icons.arrow_downward, tooltip: l.exEditMoveDown, onPressed: i < o.effects.length - 1 ? () => move(e, 1) : null),
              _NodeAction(key: ValueKey('exedit.effect.remove.${e.id}'), icon: Icons.close, tooltip: l.exEditDelete, onPressed: () => put(o.copyWith(effects: [for (final x in o.effects) if (x.id != e.id) x]))),
            ],
            body: open && (sp?.params.isNotEmpty ?? false) ? params(e, sp) : null,
          );
        }(),
      ],
      const _ExEditWire(dashed: true),
      // いちばん下: 「効果を追加」→ 効果の検索 FOW (D-731)。
      Center(
        child: OutlinedButton.icon(
          key: const ValueKey('exedit.addEffect'),
          icon: const Icon(Icons.add, size: 18),
          label: Text(l.exEditAddEffect),
          onPressed: () => _openEffectSearch(o.id),
        ),
      ),
    ];
  }
}

/// 再生位置の頭のつまみ(下向きの三角)。
class _PlayheadKnob extends CustomPainter {
  _PlayheadKnob(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(Path()..moveTo(0, 0)..lineTo(size.width, 0)..lineTo(size.width / 2, size.height)..close(), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PlayheadKnob old) => old.color != color;
}

/// 効果のノード(簡略版の TL ノード、D-728): 見出し(アイコン・名前・小さな注記・右の操作)と、開いたときの中身。上下にポートの点。
class _ExEditNode extends StatelessWidget {
  const _ExEditNode({super.key, required this.icon, required this.title, this.subtitle, this.actions = const [], this.body, this.onTap, this.selected = false, this.dim = false});
  final IconData icon;
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Widget? body;
  final VoidCallback? onTap;
  final bool selected;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = RasqTokens.of(context);
    final card = Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: selected ? tokens.link : scheme.outlineVariant, width: selected ? 1.6 : 1),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 6, offset: const Offset(0, 2))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 4, 4, 4),
            child: Row(children: [
              Icon(icon, size: 18, color: scheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(title, style: RasqTypography.caption.copyWith(fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (subtitle != null) Text(subtitle!, style: RasqTypography.caption.copyWith(fontSize: 10, color: scheme.onSurfaceVariant), maxLines: 1, overflow: TextOverflow.ellipsis),
                ]),
              ),
              ...actions,
              if (onTap != null) Icon(selected ? Icons.expand_less : Icons.expand_more, size: 18, color: scheme.onSurfaceVariant),
            ]),
          ),
        ),
        if (body != null) ...[
          Divider(height: 1, color: scheme.outlineVariant),
          Padding(padding: const EdgeInsets.fromLTRB(10, 4, 4, 6), child: body!),
        ],
      ]),
    );
    return Opacity(opacity: dim ? 0.55 : 1, child: card);
  }
}

/// ノードのあいだの線(上と下にポートの点)。[dashed] = 「効果を追加」へ(まだ繋がっていない)。
class _ExEditWire extends StatelessWidget {
  const _ExEditWire({this.dashed = false});
  final bool dashed;
  @override
  Widget build(BuildContext context) => Center(child: CustomPaint(size: const Size(12, 22), painter: _WirePainter(Theme.of(context).colorScheme.outline, dashed)));
}

class _WirePainter extends CustomPainter {
  _WirePainter(this.color, this.dashed);
  final Color color;
  final bool dashed;
  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2;
    final line = Paint()
      ..color = color
      ..strokeWidth = 2;
    if (dashed) {
      for (var y = 4.0; y < size.height - 4; y += 6) {
        canvas.drawLine(Offset(x, y), Offset(x, math.min(y + 3, size.height - 4)), line);
      }
    } else {
      canvas.drawLine(Offset(x, 3), Offset(x, size.height - 3), line);
    }
    final dot = Paint()..color = color;
    canvas.drawCircle(Offset(x, 3), 3, dot);
    if (!dashed) canvas.drawCircle(Offset(x, size.height - 3), 3, dot);
  }

  @override
  bool shouldRepaint(_WirePainter old) => old.color != color || old.dashed != dashed;
}

/// ノードの右の小さな操作。
class _NodeAction extends StatelessWidget {
  const _NodeAction({super.key, required this.icon, required this.tooltip, required this.onPressed});
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => IconButton(icon: Icon(icon, size: 16), tooltip: tooltip, onPressed: onPressed, visualDensity: VisualDensity.compact, padding: EdgeInsets.zero, constraints: const BoxConstraints(minWidth: 28, minHeight: 28));
}
