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
import 'package:image/image.dart' as img;
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:video_player/video_player.dart';

import '../../compose/media_file_pick.dart' show mediaMimeFor;
import '../../../app/navigation.dart';
import '../../../app/providers.dart' show overlayManagerProvider;
import '../../../l10n/l10n.dart';
import '../../../shell/app_overlay_root.dart' show fowColumnSlotsOf;
import '../../../shell/column_layout.dart' show columnLayoutProvider;
import '../../../shell/headers.dart' show RasqPageHeader;
import '../../../shell/third_column.dart' show thirdColumnProvider;
import '../../../shell/timeline_touch_gestures.dart';
import '../../child_safe/child_safe_providers.dart' show childGateProvider;
import '../../plugins/media_plugin_panel.dart' show MediaEditResult, MediaEditorOverlay, MediaExportCancel, MediaExportCancelled, MediaExportJob;
import '../../plugins/slot_plugins.dart' show SlotPlugin, slotPluginsProvider;
import '../../rai/rai_models_fow.dart' show raiModelsFowId;
import '../../rai/rai_overlay.dart' show showRai;
import '../../rai/rai_providers.dart' show RaiMode;
import '../../rai/rai_widgets.dart' show RaiHeaderIcon;
import '../foreground_retry.dart';
import '../../plugins/pro_media_editor_screen.dart' show ProEditorExtraAction, ProEditorLayerExport, videoEditTempFile;
import 'plusedit_audio.dart' show PlusEditAudioMeters, plusEditAudioShapeIds, plusEditAutoAudioLayout, plusEditIsAudioShape;
import 'plusedit_effects.dart';
import 'plusedit_export.dart';
import 'plusedit_model.dart';
import 'plusedit_plugins.dart';
import 'plusedit_rai.dart';
import 'plusedit_render.dart';
import 'plusedit_shapes.dart';
import 'plusedit_vector.dart';

/// PlusEdit を開くときに渡すもの(ルートの extra、D-728)。
/// PlusEdit に渡された素材が音声か (D-944): 拡張子が音声、または絵の大きさが無い(0×0)。
bool plusEditIsAudioSource(String name, Size? size) {
  final mime = mediaMimeFor(name);
  if (mime != null && mime.startsWith('audio/')) return true;
  return size != null && size.isEmpty;
}

class PlusEditArgs {
  const PlusEditArgs({this.bytes, required this.name, this.project, this.defer = false, this.layers = const [], this.reference, this.overlay, this.backToEditor = false});

  /// 通常の編集で重ねていた透明なコマ (D-770): 連番の絵のオブジェクトにして、動画の上に。
  final MediaEditorOverlay? overlay;

  /// 「通常の編集に戻る」を出す (D-770、通常の編集から来たとき)。
  final bool backToEditor;
  final Uint8List? bytes;
  final String name;
  final PlusEditProject? project;

  /// 通常の編集で置いたレイヤー(D-767、「PlusEdit で編集」で持ってくる)と、その座標の基準の大きさ。
  final List<ProEditorLayerExport> layers;
  final Size? reference;

  /// 書き出しを呼んだ側で裏で (D-742)。
  final bool defer;
}

/// PlusEdit モードの画面 (D-713)。上 = 見本(いまの位置でいちばん上のレイヤーの動画)、中 = 道具(足す・再生・ぼかし・拡大)、
/// 下 = タイムライン(左にレイヤーの番号、上に秒の目盛り、オブジェクトは帯。押すと選ぶ、長押しして動かすと時間とレイヤーを
/// 移す、目盛りや空いた所を押すと再生位置)。選んだオブジェクトの効果は下のパネルで変える。「書き出す」で mp4 にして返す。
class PlusEditScreen extends StatefulWidget {
  const PlusEditScreen({super.key, this.bytes, this.name = 'video.mp4', this.project, this.preview, this.deferExport = false, this.importLayers = const [], this.importReference, this.importOverlay, this.backToEditor = false});

  /// 通常の編集で重ねていた透明なコマ (D-770)。
  final MediaEditorOverlay? importOverlay;

  /// 「通常の編集に戻る」を出す (D-770)。
  final bool backToEditor;

  /// 通常の編集で置いたレイヤー (D-767): 動画の上のレイヤーに、1 つずつ絵のオブジェクトとして。
  final List<ProEditorLayerExport> importLayers;
  final Size? importReference;

  /// 「書き出す」で待たずに閉じ、[MediaEditResult.deferred] を返す(コンポーザーが裏で書き出す、D-742)。
  final bool deferExport;

  /// 最初の動画(コンポーザーの添付)。
  final Uint8List? bytes;
  final String name;

  /// テスト用: 最初から渡す中身(ファイルや端末の口を使わない)。
  final PlusEditProject? project;

  /// テスト用: 見本の代わり。
  final Widget Function(BuildContext context, PlusEditObject? top, Duration at)? preview;

  @override
  State<PlusEditScreen> createState() => _PlusEditScreenState();
}

class _PlusEditScreenState extends State<PlusEditScreen> {
  PlusEditProject? _p;
  String? _selected;
  Duration _at = Duration.zero;
  double _pxPerSec = 60;
  final _timelineScroll = ScrollController();
  ScrollHoldController? _timelineHold;
  double? _pinchScrollTarget;
  bool _touchChord = false;
  PlusEditProject? _moveBase;
  PlusEditRaiEditors? _raiEditors;
  ModalRoute<dynamic>? _route;
  bool _playing = false;
  Timer? _tick;
  String? _error;
  double? _progress;
  int _seq = 0;

  /// 見本でのプラグインの変形 / 図形 (D-719): 0.1 秒ごとに聞き、届いたものを使う(効果の中身が変われば聞き直す)。
  final Map<String, Object?> _pluginCache = {};
  final Set<String> _pluginPending = {};

  T? _pluginValue<T>(PlusEditEffect e, Future<T?> Function() fetch) {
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
  PlusEditPluginHooks? _hooks;

  /// 組み込みのシェーダー(D-716、読めたら見本に効く)。
  PlusEditShaders? _shaders;

  /// 効果の宣言(組み込み + プラグイン、D-718)とプラグインのカーブ。
  List<PlusEditEffectSpec> get _specs => [...plusEditBuiltinEffects, ..._pluginSpecs];
  List<PlusEditEffectSpec> _pluginSpecs = const [];
  Map<String, List<double>> _curves = const {};
  PlusEditEffectSpec? _specOf(String id) => _specs.where((x) => x.id == id).firstOrNull;

  /// 中身が変わった印(オブジェクトの FOW が描き直すため、D-714)。
  final _rev = ValueNotifier<int>(0);

  /// 画面(キャンバス)の場所を測る印 (D-755)。
  final _stageKey = GlobalKey();

  /// 2 カラムのときの PlusEdit の FOW の置き場 (D-755、ユーザー指定 2026-11-29「2 カラムモードの時に FOW 展開をデフォルトで右に
  /// 出現するようにして、動画プレビューに FOW が被った時には逆サイドへ移動」): 既定は右のカラム。FOW の高さ・中身が変わるたびに
  /// 見直し、いじっているオブジェクト(無ければ画面)に右の FOW が被るなら、被りの少ない側へ移す。返すのは見張りを外す関数。
  VoidCallback _placeFow(FowSpec spec, {String? objectId}) {
    List<FowColumnSlot> slots() {
      try {
        final c = ProviderScope.containerOf(context, listen: false);
        return fowColumnSlotsOf(context, thirdColumnOccupied: c.read(thirdColumnProvider) != null, layout: c.read(columnLayoutProvider));
      } catch (_) {
        return const [];
      }
    }

    final initial = slots();
    if (initial.length < 2) return () {};
    spec.columnIndex = initial.length - 1;
    void update() {
      if (!mounted || spec.dragging.value || spec.pinnedWall != 0) return;
      final s = slots();
      final avoid = _avoidRect(objectId);
      if (s.length < 2 || avoid == null) return;
      final col = plusEditFowColumn(slots: s, fowWidth: spec.maxWidth ?? double.infinity, fowTop: MediaQuery.sizeOf(context).height * (1 - spec.heightFactor.value), avoid: avoid);
      if (col == spec.columnIndex) return;
      spec.columnIndex = col;
      try {
        ProviderScope.containerOf(context, listen: false).read(overlayManagerProvider).requestRebuild();
      } catch (_) {}
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => update());
    spec.heightFactor.addListener(update);
    spec.dragging.addListener(update);
    _rev.addListener(update);
    return () {
      spec.heightFactor.removeListener(update);
      spec.dragging.removeListener(update);
      _rev.removeListener(update);
    };
  }

  /// FOW に被せたくない場所(画面の座標): いじっているオブジェクトが今の時刻に見えていればその枠(画面の中だけ)、無ければ画面。
  Rect? _avoidRect(String? objectId) {
    final box = _stageKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    final stage = box.localToGlobal(Offset.zero) & box.size;
    final o = objectId == null ? null : _p?.byId(objectId);
    if (o == null || !o.isVisual || _at < o.start || _at >= o.end) return stage;
    final r = o.rectAt(box.size, o.progressAt(_at), curves: _curves).shift(stage.topLeft).intersect(stage);
    return r.width > 0 && r.height > 0 ? r : stage;
  }

  void _set(PlusEditProject p) {
    setState(() => _p = p);
    _rev.value++;
    _prepareAudio(p);
  }

  /// 音声のオブジェクト (D-947): 合わせる音の標本を読んでおく(読めたら見本を描き直す)。
  void _prepareAudio(PlusEditProject p) {
    if (!PlusEditAudioMeters.needed(p)) return;
    unawaited(() async {
      await PlusEditAudioMeters.prepare(p, await getTemporaryDirectory(), onLoaded: () {
        if (mounted) setState(() {});
      });
    }());
  }

  void _touchActivity(bool active) {
    setState(() => _touchChord = active);
    if (active && _timelineScroll.hasClients) {
      _timelineHold = _timelineScroll.position.hold(() => _timelineHold = null);
    } else if (!active) {
      _timelineHold?.cancel();
    }
  }

  void _pinch(double scale, Offset focal) {
    final old = _pxPerSec;
    final next = (old * scale).clamp(15.0, 400.0);
    if (old == next) return;
    final scroll = _timelineScroll;
    final focalX = math.max(0.0, focal.dx - _labelW);
    final target = scroll.hasClients
        ? ((_pinchScrollTarget ?? scroll.offset) + focalX) * next / old - focalX
        : null;
    _pinchScrollTarget = target;
    setState(() => _pxPerSec = next);
    if (target != null) {
      // The scroll extent still belongs to the old scale.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _pinchScrollTarget != target) return;
        _pinchScrollTarget = null;
        if (scroll.hasClients) scroll.jumpTo(target.clamp(0.0, scroll.position.maxScrollExtent));
      });
    }
  }

  void _moveWithThreeFingers(Offset delta) {
    final base = _moveBase;
    final obj = base?.byId(_selected ?? '');
    if (base == null || obj == null) return;
    final moved = base.move(
      obj.id,
      start: obj.start + _time(delta.dx),
      layer: (obj.layer + (delta.dy / _rowH).round()).clamp(0, base.layerCount - 1),
    );
    _set(moved);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
    final ProviderContainer container;
    try {
      container = ProviderScope.containerOf(context, listen: false);
    } on StateError {
      return;
    }
    final editors = container.read(plusEditRaiEditorsProvider);
    if (!identical(editors, _raiEditors)) {
      _raiEditors?.unregister(this);
      _raiEditors = editors;
      editors.register(this, () {
        final project = _p;
        final objectPanelOpen =
            _overlay?.entries.any((entry) => entry.id.startsWith('exedit.')) ?? false;
        if (project == null || _route?.isCurrent == false || _progress != null ||
            _touchChord || objectPanelOpen) {
          return null;
        }
        return PlusEditRaiEditor(
          project: project,
          selected: _selected,
          at: _at,
          seek: (at) => setState(() => _at = at),
          select: (id) => setState(() => _selected = id),
          update: _set,
          newId: _newId,
          audioObjectName: context.l10n.plusEditAudioObject,
        );
      });
    }
  }

  static const _rowH = 44.0;
  static const _labelW = 72.0;

  OverlayManager? _overlay;

  @override
  void initState() {
    super.initState();
    // 下の FOW(コンポーザーなど)は退避 (D-734、ユーザー指摘 2026-11-27「PlusEdit で投稿 FOW が出てきて保存できない」):
    // メディアの加工の画面と同じく、PlusEdit の FOW(`exedit.*`)だけ出す。閉じると戻す。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        final m = ProviderScope.containerOf(context, listen: false).read(overlayManagerProvider);
        _overlay = m;
        m.setFowSuspend(_suspendOthers);
      } catch (_) {}
    });
    unawaited(PlusEditShaders.load().then((s) => mounted ? setState(() => _shaders = s) : null));
    // 書き出しの記録 (D-765): 一時フォルダの exedit_export.log。
    unawaited(getTemporaryDirectory().then((d) => plusEditLogFile = File('${d.path}/exedit_export.log'), onError: (_) => null));
    // 動いているプラグインの ExE の効果とカーブ (D-718)。
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_loadPlugins()));
    if (widget.project != null) {
      _p = widget.project;
      _prepareAudio(widget.project!);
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
    final curves = await loadPlusEditCurves(plugins);
    if (!mounted) return;
    setState(() {
      _pluginSpecs = [for (final p in plugins) ...plusEditSpecsOf(p.manifest.id, p.manifest.exedit)];
      _curves = curves;
      _hooks = SlotPlusEditHooks(plugins);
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

  /// 最初の動画の、この画面のファイル(手を加えていなければ「通常の編集に戻る」で書き出し直さない、D-770)。
  String? _originalPath;

  /// 通常の編集に戻る (D-770、ユーザー指定 2026-11-29「PlusEdit から通常画面に戻る、透明な動画形式に焼き込む」): 手を加えて
  /// いない動画・音声は 1 本の動画に(元のままならそのまま)、図形・絵・効果の掛かった動画などは透明なコマ(連番の PNG)に
  /// 焼き込み、通常の編集で動画の上に重ねる。動画が残らなければ全部を 1 本に焼き込む。
  Future<void> _backToEditor() async {
    final p = _p;
    if (p == null) return;
    if (plusEditLimitError(p) != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.plusEditTooLong)));
      return;
    }
    final split = plusEditSplitForEditor(p);
    final specs = _specs;
    PlusEditEffectSpec? specOf(String id) => specs.where((x) => x.id == id).firstOrNull;
    setState(() => _progress = 0);
    try {
      Uint8List bytes;
      MediaEditorOverlay? overlay;
      final base = split.base;
      if (base == null) {
        // 動画が残らない: 全部を 1 本に。
        bytes = (await _exportJob(p)((v) => mounted ? setState(() => _progress = v) : null, MediaExportCancel())).bytes;
      } else {
        if (_originalPath != null && widget.bytes != null && plusEditIsUntouchedOriginal(base, _originalPath!)) {
          bytes = widget.bytes!;
        } else {
          bytes = (await _exportJob(base)((v) => mounted ? setState(() => _progress = v == null ? null : v * 0.3) : null, MediaExportCancel())).bytes;
        }
        if (split.overlay.objects.isNotEmpty) {
          final dir = Directory('${(await getTemporaryDirectory()).path}/exedit-overlay-${DateTime.now().microsecondsSinceEpoch}')..createSync(recursive: true);
          await exportPlusEditFrames(
            project: split.overlay,
            workDir: dir.parent,
            specOf: specOf,
            fps: _fps,
            shaders: _shaders,
            hooks: _hooks,
            curves: _curves,
            sequenceDir: dir.path,
            onProgress: (v) => mounted ? setState(() => _progress = 0.3 + v * 0.7) : null,
          );
          overlay = MediaEditorOverlay(dir: dir.path, fps: _fps.toDouble());
        }
      }
      if (!mounted) return;
      final n = widget.name;
      final dot = n.lastIndexOf('.');
      Navigator.of(context).pop(MediaEditResult.backToEditor(bytes: bytes, mimeType: 'video/mp4', name: '${dot > 0 ? n.substring(0, dot) : n}.mp4', overlay: overlay));
    } catch (e) {
      plusEditLog('back to editor failed: $e');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.plusEditExportFailed('$e'))));
    } finally {
      if (mounted) setState(() => _progress = null);
    }
  }

  /// 通常の編集のレイヤー 1 つを、持ってくる形に (D-767 / D-774): 描いた線・テキスト・絵文字はデータのまま、ほかは絵のファイルに。
  Future<PlusEditLayerImport> _importOf(Directory dir, ProEditorLayerExport l, String fileName) async {
    if (l.vector != null && l.data != null) {
      return PlusEditLayerImport(kind: l.vector == 'paint' ? PlusEditKind.paint : PlusEditKind.text, data: l.data, size: l.size, offset: l.offset, name: l.name, rotation: l.rotation, flipX: l.flipX, flipY: l.flipY);
    }
    final f = await videoEditTempFile(dir, fileName);
    await f.writeAsBytes(l.bytes, flush: true);
    return PlusEditLayerImport(path: f.path, size: l.size, offset: l.offset, name: l.name);
  }

  Future<void> _open() async {
    final bytes = widget.bytes;
    if (bytes == null) return;
    try {
      final (path, duration, size) = await _materialize(bytes, widget.name);
      // 文言は待ったあとで読む (D-777、ユーザー指摘 2026-11-30「Android で PlusEdit が動かない」): `_open` は initState から呼ぶので、
      // 最初の await の前に context(Localizations)を読むと「initState が終わる前に dependOnInheritedWidget」で落ちていた。
      if (!mounted) return;
      final l10nOverlay = context.l10n.plusEditKindSequence;
      _originalPath = path;
      // 通常の編集で置いたレイヤー (D-767): 絵のファイルにして、動画の上に 1 つずつ。
      final imports = <PlusEditLayerImport>[];
      final ref = widget.importReference;
      if (ref != null) {
        final dir = await getTemporaryDirectory();
        for (final l in widget.importLayers) {
          imports.add(await _importOf(dir, l, 'layer.png'));
        }
      }
      if (!mounted) return;
      // 音声から来たとき (D-944、全画面メディア編集の音声にも「PlusEdit で編集」): 絵が無いので、音声のオブジェクトにして
      // 画面は 16:9 の既定の大きさ(音声書き出しのオブジェクトや図形を上に置ける)。
      final audioSource = plusEditIsAudioSource(widget.name, size);
      final audioObjectName = context.l10n.plusEditAudioObject;
      final opened = PlusEditProject(
            canvas: audioSource ? const Size(1280, 720) : size ?? const Size(1280, 720),
            objects: [
              PlusEditObject(id: _newId(), kind: audioSource ? PlusEditKind.audio : PlusEditKind.video, layer: 0, start: Duration.zero, length: duration, path: path, name: widget.name, sourceLength: duration),
              if (ref != null) ...plusEditObjectsFromLayers(imports, reference: ref, firstLayer: 1, start: Duration.zero, length: duration, newId: _newId),
              // 通常の編集で重ねていた透明なコマ (D-770): 1 つの連番の絵に(いちばん上)。
              if (widget.importOverlay case final ov?)
                PlusEditObject(id: _newId(), kind: PlusEditKind.image, layer: 1 + (ref == null ? 0 : imports.length), start: Duration.zero, length: duration, path: ov.dir, name: l10nOverlay, sequenceFps: ov.fps, sourceLength: duration),
            ],
          );
      // 音声から開いたら、音声のアイコン・波形・シークバーを置いておく (D-961)。
      setState(() => _p = audioSource ? plusEditAutoAudioLayout(opened, newId: _newId, name: audioObjectName) : opened);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  static bool _suspendOthers(RasqOverlayEntry e) =>
      !e.id.startsWith('exedit.') && e.id != raiModelsFowId;

  @override
  void dispose() {
    _raiEditors?.unregister(this);
    _timelineHold?.cancel();
    _timelineScroll.dispose();
    _overlay?.releaseFowSuspend(_suspendOthers);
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
  PlusEditObject? _topAt(Duration at) {
    final p = _p;
    if (p == null) return null;
    final shown = [for (final o in p.objects) if (o.kind == PlusEditKind.video && o.start <= at && at < o.end) o]..sort((a, b) => b.layer.compareTo(a.layer));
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
        if (o.isVisual && o.start <= _at && _at < o.end) o,
    ]..sort((a, b) => a.layer.compareTo(b.layer));
    Widget stage = LayoutBuilder(builder: (context, box) {
      return Stack(children: [
        for (final o in shown)
          () {
            final rect = o.rectAt(box.biggest, o.progressAt(_at), curves: _curves);
            Widget face;
            if (o.kind == PlusEditKind.video) {
              final c = _players.putIfAbsent(o.path!, () => VideoPlayerController.file(File(o.path!))..initialize().then((_) => mounted ? setState(() {}) : null));
              if (c.value.isInitialized) unawaited(c.seekTo(plusEditSourceTime(o, _at, curves: _curves)));
              face = c.value.isInitialized ? VideoPlayer(c) : const SizedBox.shrink();
            } else if (o.isVector) {
              // ベクター (D-774): レイヤーのデータで描く(向きもここで)。
              face = CustomPaint(painter: PlusEditVectorPainter(o, rotationDeg: o.propAt('rotation', o.progressAt(_at), curves: _curves)), size: rect.size);
            } else if (o.kind == PlusEditKind.image) {
              // 絵のオブジェクト (D-767): 枠に収める(書き出しと同じ)。
              final file = o.sequenceFps != null ? o.sequenceFrameAt(_at) : o.path;
              face = file == null ? const SizedBox.shrink() : Image.file(File(file), fit: BoxFit.contain, gaplessPlayback: true, errorBuilder: (_, _, _) => const SizedBox.shrink());
              // 向き・反転 (D-773): 書き出しと同じく、枠の中心のまわり。
              final deg = o.propAt('rotation', o.progressAt(_at), curves: _curves);
              if (deg != 0 || o.flipX || o.flipY) {
                face = Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.rotationZ(deg * math.pi / 180)..scaleByDouble(o.flipX ? -1.0 : 1.0, o.flipY ? -1.0 : 1.0, 1, 1),
                  child: face,
                );
              }
            } else {
              final se = plusEditShapeEffect(o, _specOf);
              final ops = se != null && se.$2.pluginId != null && _hooks != null
                  ? _pluginValue<List<PlusEditDrawOp>>(se.$1, () => _hooks!.shape(se.$2, rect.size, se.$1.valuesAt(o.progressAt(_at), se.$2, curves: _curves), _at.inMilliseconds / 1000))
                  : null;
              final audio = se != null && plusEditIsAudioShape(se.$2.id) && _p != null ? PlusEditAudioMeters.frameAt(_p!, _at) : null;
              face = CustomPaint(painter: PlusEditShapePainter(o, _at, _specOf, curves: _curves, pluginOps: ops, audio: audio), size: rect.size);
            }
            return Positioned.fromRect(
              key: ValueKey('exedit.preview.${o.id}'),
              rect: rect,
              child: Opacity(
                opacity: o.propAt('opacity', o.progressAt(_at), curves: _curves).clamp(0, 1).toDouble(),
                child: PlusEditEffectsPreview(
                  screenSize: box.biggest,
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
      if (f.kind == PlusEditKind.filter && f.start <= _at && _at < f.end) {
        final fp = f.progressAt(_at);
        stage = ColorFiltered(colorFilter: ColorFilter.matrix(plusEditColorMatrix(brightness: f.propAt('brightness', fp, curves: _curves), contrast: f.propAt('contrast', fp, curves: _curves), saturation: f.propAt('saturation', fp, curves: _curves))), child: stage);
      }
    }
    if (p.blur > 0) stage = ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: p.blur, sigmaY: p.blur), child: stage);
    return ColoredBox(color: Colors.black, child: Center(child: AspectRatio(aspectRatio: w / h, child: ClipRect(key: _stageKey, child: stage))));
  }

  /// 時刻の見せ方(分:秒.1)。
  static String _clock(Duration d) => '${d.inMinutes}:${(d.inMilliseconds / 1000 % 60).toStringAsFixed(1).padLeft(4, '0')}';

  /// 見本 + 再生の操作 (D-735、ユーザー指定 2026-11-27「再生ボタンと現在の秒数は上のプレビュー内に、秒数は右下」):
  /// 見本を押すと再生 / 一時停止、止まっている間は真ん中に再生ボタン、右下に「いま / 全体」。
  Widget _previewArea(BuildContext context, PlusEditProject p) {
    const shadow = [Shadow(color: Colors.black87, blurRadius: 4)];
    return Stack(fit: StackFit.expand, children: [
      _preview(context),
      Positioned.fill(
        child: Semantics(
          button: true,
          label: context.l10n.plusEditPlay,
          child: GestureDetector(key: const ValueKey('exedit.play'), behavior: HitTestBehavior.translucent, onTap: _togglePlay),
        ),
      ),
      if (!_playing)
        Center(
          child: IgnorePointer(
            child: Container(
              key: const ValueKey('exedit.play.button'),
              width: 64,
              height: 64,
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.3), shape: BoxShape.circle),
              child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 44),
            ),
          ),
        ),
      Positioned(
        right: 8,
        bottom: 6,
        child: IgnorePointer(
          child: Text('${_clock(_at)}/${_clock(p.duration)}', key: const ValueKey('exedit.time'), style: RasqTypography.bodySmall.copyWith(color: Colors.white, fontWeight: FontWeight.w600, shadows: shadow, fontFeatures: const [FontFeature.tabularFigures()])),
        ),
      ),
    ]);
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

  /// テキスト・ステッカー・ノート・絵文字 (D-768、ユーザー指定 2026-11-29「プリセット系オブジェクトは PlusEdit のアセットでも」):
  /// 通常の編集の画面を透明な画面(この画面と同じ縦横比)で開き、そこで置いたものを「PlusEdit に置く」で 1 つずつ絵のオブジェクトに
  /// (再生位置から 3 秒、空いたレイヤーへ)。「完了」で閉じたら、出来上がりを画面いっぱいの 1 枚に。
  Future<void> _addPreset() async {
    final p = _p;
    if (p == null) return;
    final k = math.min(1.0, 1280 / math.max(p.canvas.width, p.canvas.height));
    final blank = Uint8List.fromList(img.encodePng(img.Image(width: math.max(2, (p.canvas.width * k).round()), height: math.max(2, (p.canvas.height * k).round()), numChannels: 4)));
    ({List<ProEditorLayerExport> layers, Size reference})? carried;
    final done = await context.pushProMediaEditor(bytes: blank, name: 'exedit-preset.png', mimeType: 'image/png', extraActions: [
      ProEditorExtraAction(id: 'exedit.place', label: context.l10n.plusEditPresetPlace, icon: Icons.view_timeline_outlined, onTap: (editor) async {
        try {
          carried = await editor.captureLayers();
        } catch (e) {
          debugPrint('exedit: capture layers $e');
        }
        editor.close();
      }),
    ]);
    if (!mounted) return;
    final imageLabel = context.l10n.plusEditKindImage;
    final dir = await getTemporaryDirectory();
    final imports = <PlusEditLayerImport>[];
    var reference = const Size(1, 1);
    if (carried case final c?) {
      reference = c.reference;
      for (final l in c.layers) {
        imports.add(await _importOf(dir, l, 'preset.png'));
      }
    } else if (done != null && done.job == null && done.bytes.isNotEmpty) {
      final f = await videoEditTempFile(dir, done.name ?? 'preset.png');
      await f.writeAsBytes(done.bytes, flush: true);
      imports.add(PlusEditLayerImport(path: f.path, size: reference, offset: Offset.zero, name: imageLabel));
    }
    if (!mounted || imports.isEmpty) return;
    final objs = plusEditObjectsFromLayers(imports, reference: reference, firstLayer: 0, start: _at, length: const Duration(seconds: 3), newId: _newId);
    var q = _p!;
    // 動画などの上に、置いた順に重ねる(空いたレイヤーを下から探す)。
    var layer = 0;
    for (final o in objs) {
      while (!q.isFree(layer, o.start, o.length)) {
        layer++;
      }
      q = q.add(o.copyWith(layer: layer));
      layer++;
    }
    _set(q);
    setState(() => _selected = objs.last.id);
  }

  Future<void> _addMedia(PlusEditKind kind) async {
    final p = _p;
    if (p == null) return;
    final file = await fs.openFile(acceptedTypeGroups: [
      kind == PlusEditKind.video
          ? const fs.XTypeGroup(label: 'video', extensions: ['mp4', 'mov', 'm4v', 'webm'], mimeTypes: ['video/*'], uniformTypeIdentifiers: ['public.movie'])
          : const fs.XTypeGroup(label: 'audio', extensions: ['mp3', 'm4a', 'aac', 'wav', 'ogg', 'flac'], mimeTypes: ['audio/*'], uniformTypeIdentifiers: ['public.audio']),
    ]);
    if (file == null || !mounted) return;
    final (path, duration, _) = await _materialize(await file.readAsBytes(), file.name);
    if (!mounted) return;
    _addAt(PlusEditObject(id: _newId(), kind: kind, layer: 0, start: _at, length: duration, path: path, name: file.name, sourceLength: duration));
  }

  void _addFilter() => _addAt(PlusEditObject(id: _newId(), kind: PlusEditKind.filter, layer: 0, start: _at, length: const Duration(seconds: 3), name: context.l10n.plusEditFilter));

  /// 図形 (D-716): 中身は扇形から(配下の図形の効果で描く)。
  void _addShape() => _addAt(PlusEditObject(
        id: _newId(),
        kind: PlusEditKind.shape,
        layer: 0,
        start: _at,
        length: const Duration(seconds: 3),
        name: context.l10n.plusEditShape,
        effects: [PlusEditEffect(id: _newId(), spec: 'fan')],
      ));

  /// 音声のオブジェクト (D-947): 図形のオブジェクトで、中身は音声の波形から(種類の行でアイコン / シークバーに替えられる)。
  /// 長さは合わせる音声の残り(無ければ 3 秒)。
  void _addAudioShape() {
    final p = _p;
    final sound = p?.objects.where((o) => (o.kind == PlusEditKind.audio || o.kind == PlusEditKind.video) && o.start <= _at && _at < o.end).firstOrNull;
    _addAt(PlusEditObject(
      id: _newId(),
      kind: PlusEditKind.shape,
      layer: 0,
      start: _at,
      length: sound == null ? const Duration(seconds: 3) : sound.end - _at,
      name: context.l10n.plusEditAudioObject,
      effects: [PlusEditEffect(id: _newId(), spec: 'audioWave')],
    ));
  }

  /// 音声のオブジェクトの自動配置 (D-961)。
  void _autoAudioLayout() {
    final p = _p;
    if (p == null) return;
    final next = plusEditAutoAudioLayout(p, newId: _newId, name: context.l10n.plusEditAudioObject);
    if (identical(next, p)) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(context.l10n.plusEditAudioAutoLayoutAlready)));
      return;
    }
    _set(next);
  }

  /// グループ (D-715): 下の 3 レイヤーに配下の効果をまとめてかける(効果は FOW で足す)。
  void _addGroup() => _addAt(PlusEditObject(id: _newId(), kind: PlusEditKind.group, layer: 0, start: _at, length: const Duration(seconds: 3), name: context.l10n.plusEditGroup, groupLayers: 3));

  /// 再生位置に、空いているいちばん下のレイヤーへ置く(フィルタは動画の上に効くよう、いちばん上の次から探す)。
  /// [layer] を渡すと、そのレイヤーから空いた所を探す(空いた所の長押しのメニュー、D-737)。
  void _addAt(PlusEditObject o, {int? atLayer}) {
    final p = _p!;
    var layer = o.kind == PlusEditKind.filter ? p.objects.fold(-1, (a, x) => math.max(a, x.layer)) + 1 : 0;
    // グループは下のレイヤーにかけるので、いちばん上(番号の小さい側)の空いた所へ。
    if (o.kind == PlusEditKind.group) layer = 0;
    if (atLayer != null) layer = atLayer;
    while (!p.isFree(layer, o.start, o.length)) {
      layer++;
    }
    _set(p.add(o.copyWith(layer: layer)));
    setState(() => _selected = o.id);
  }

  // ── 書き出す ────────────────────────────────────────────────────

  /// 書き出しの中身 (D-742): 画面に依らない(閉じたあとにコンポーザーが裏で走らせられる)。速さを変えたオブジェクトの素材を
  /// 書き出し直し → 効果・図形・グループがあればフレームの道 (D-717)、無ければ合成。
  MediaExportJob _exportJob(PlusEditProject p) {
    final specs = _specs;
    PlusEditEffectSpec? specOf(String id) => specs.where((x) => x.id == id).firstOrNull;
    final fps = _fps, shaders = _shaders, hooks = _hooks, curves = _curves;
    final n = widget.name;
    final dot = n.lastIndexOf('.');
    final outName = '${dot > 0 ? n.substring(0, dot) : n}.mp4';
    final run = _exportRun(p, specOf: specOf, fps: fps, shaders: shaders, hooks: hooks, curves: curves, outName: outName);
    return (onProgress, cancel) async {
      try {
        return await run(onProgress, cancel);
      } catch (e, st) {
        plusEditLog('export failed: $e\n$st');
        rethrow;
      }
    };
  }

  /// [_exportJob] の本体。
  Future<MediaEditResult> Function(void Function(double? v) onProgress, MediaExportCancel cancel) _exportRun(PlusEditProject p, {required PlusEditEffectSpec? Function(String id) specOf, required int fps, required PlusEditShaders? shaders, required PlusEditPluginHooks? hooks, required Map<String, List<double>> curves, required String outName}) {
    return (onProgress, cancel) async {
      final stamp = DateTime.now().microsecondsSinceEpoch;
      // 止めたら (D-747): 走っている書き出し直し / 合成を止め、フレームの道は次の区切りで止まる。
      final renderIds = <String>[];
      cancel.onCancel(() {
        for (final id in renderIds) {
          unawaited(pve.ProVideoEditor.instance.cancel(id).then((_) {}, onError: (_) {}));
        }
      });
      void check() {
        if (cancel.cancelled) throw const MediaExportCancelled();
      }
      final dir = await getTemporaryDirectory();
      // 再生速度を変えたオブジェクト (D-714): 合成の前に、その速さで書き出し直した素材を作る(合成は速さを変えられない)。
      final rendered = <String, String>{};
      final jobs = p.speedJobs(idPrefix: 'exedit-speed-$stamp');
      if (jobs.isNotEmpty) onProgress(null);
      for (final e in jobs.entries) {
        check();
        renderIds.add(e.value.id);
        final bytes = await runInForeground(() => pve.ProVideoEditor.instance.renderVideo(e.value), log: plusEditLog);
        final f = await videoEditTempFile(dir, 'speed-$stamp-${rendered.length}.mp4');
        await f.writeAsBytes(bytes, flush: true);
        rendered[e.key] = f.path;
      }
      plusEditLog('job start frames=${p.needsFrameRender} speedJobs=${jobs.length}');
      if (p.needsFrameRender) {
        onProgress(0);
        check();
        final file = await exportPlusEditFrames(project: p, workDir: dir, specOf: specOf, fps: fps, shaders: shaders, hooks: hooks, curves: curves, speedRendered: rendered, onProgress: onProgress, cancelled: () => cancel.cancelled);
        check();
        final bytes = await file.readAsBytes();
        unawaited(file.delete().then((_) {}, onError: (_) {}));
        return MediaEditResult(bytes: bytes, mimeType: 'video/mp4', name: outName);
      }
      check();
      final data = p.toRenderData(id: 'exedit-$stamp', speedRendered: rendered);
      if (data == null) throw StateError('PlusEdit: no video');
      renderIds.add(data.id);
      onProgress(0);
      StreamSubscription<pve.ProgressModel>? sub;
      try {
        try {
          sub = data.progressStream.listen((e) => onProgress(e.progress.clamp(0.0, 1.0)), onError: (Object _) {});
        } catch (_) {}
        final bytes = await runInForeground(() => pve.ProVideoEditor.instance.renderVideo(data), log: plusEditLog);
        check();
        return MediaEditResult(bytes: bytes, mimeType: 'video/mp4', name: outName);
      } finally {
        await sub?.cancel();
      }
    };
  }

  Future<void> _export() async {
    final p = _p;
    if (p == null) return;
    // 書き出せないものは、ここで知らせる(閉じる前に)。
    if (p.needsFrameRender && plusEditLimitError(p) != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.plusEditTooLong)));
      return;
    }
    if (!p.needsFrameRender && p.toRenderData(id: 'check') == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.plusEditNeedVideo)));
      return;
    }
    final job = _exportJob(p);
    // コンポーザーから開いたとき (D-742): 待たずに閉じ、書き出しはコンポーザーが裏で(stick にして、ほかの画面を見られる)。
    if (widget.deferExport) {
      Navigator.of(context).pop(MediaEditResult.deferred(job: job, mimeType: 'video/mp4', name: widget.name));
      return;
    }
    setState(() => _progress = 0);
    try {
      final r = await job((v) => mounted ? setState(() => _progress = v) : null, MediaExportCancel());
      if (!mounted) return;
      Navigator.of(context).pop(r);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.plusEditExportFailed('$e'))));
    } finally {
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
        title: l.plusEditTitle,
        showMore: false,
        // 閉じると編集をやめる (D-772、ユーザー指定 2026-11-30「PlusEdit の < ボタンは × ボタンに」)。
        closeIcon: true,
        actions: [
          if (_raiEditors != null)
            Consumer(builder: (context, ref, _) {
              if (ref.watch(childGateProvider).raiBlockReason('exedit.get') != null) {
                return const SizedBox.shrink();
              }
              return IconButton(
                key: const ValueKey('exedit.rai'),
                icon: const RaiHeaderIcon(),
                tooltip: 'RAi',
                onPressed: p == null || _progress != null ? null : () => showRai(ref, mode: RaiMode.assistant, asking: true),
              );
            }),
          if (widget.backToEditor)
            IconButton(key: const ValueKey('exedit.backToEditor'), icon: const RasqGlyphIcon(RasqGlyph.plusEdit), tooltip: l.plusEditBackToEditor, onPressed: p == null || _progress != null ? null : _backToEditor),
          TextButton(key: const ValueKey('exedit.export'), onPressed: p == null || _progress != null ? null : _export, child: Text(l.plusEditExport)),
        ],
      ),
      body: _error != null
          ? RasqEmptyView(title: l.plusEditOpenFailed, hint: _error)
          : p == null
              ? const RasqLoading()
              : TimelineTouchGestures(
                  onActivityChanged: _touchActivity,
                  onPinch: _pinch,
                  onMoveStart: () => _moveBase = _progress == null ? _p : null,
                  onMoveUpdate: _moveWithThreeFingers,
                  onMoveEnd: (canceled) {
                    final base = _moveBase;
                    _moveBase = null;
                    if (canceled && base != null) _set(base);
                  },
                  child: Column(children: [
                    SizedBox(height: MediaQuery.sizeOf(context).height * 0.3, width: double.infinity, child: _previewArea(context, p)),
                    if (_progress != null) LinearProgressIndicator(value: _progress),
                    _toolbar(context, p),
                    const Divider(height: 1),
                    Expanded(child: _timeline(context, p)),
                  ]),
                ),
    );
  }

  /// 道具の種類 (D-733、ユーザー指定 2026-11-27「操作 UI のボタンをジャンルごとに分ける」): 素材 / オブジェクト / 画面 / 表示。
  /// D-756 (ユーザー指定 2026-11-29「初期状態では丸ボタンの横方向 ListView、タップで角丸四角の選択 ListView(丸ボタンとは逆サイドに
  /// × ボタン)」): null = 種類の丸いボタンを横に並べているところ。
  String? _toolGenre;

  static const _toolGenres = ['media', 'object', 'scene', 'view'];

  String _genreLabel(BuildContext context, String g) {
    final l = context.l10n;
    return switch (g) { 'object' => l.plusEditGenreObject, 'scene' => l.plusEditGenreScene, 'view' => l.plusEditGenreView, _ => l.plusEditGenreMedia };
  }

  static IconData _genreIcon(String g) => switch (g) { 'object' => Icons.category_outlined, 'scene' => Icons.wb_iridescent_outlined, 'view' => Icons.zoom_in, _ => Icons.perm_media_outlined };

  /// 道具のボタンから出すメニュー。
  Future<T?> _toolMenu<T>(BuildContext buttonContext, String id, List<RasqDropdownItem<T>> items) async {
    final box = buttonContext.findRenderObject();
    if (box is! RenderBox || !box.attached) return null;
    final manager = ProviderScope.containerOf(context, listen: false).read(overlayManagerProvider);
    return manager.showDropdown<T>(id: id, anchor: box.localToGlobal(Offset.zero) & box.size, dense: true, items: items);
  }

  /// 道具の行 (D-733 → D-736 → D-756): 最初は種類の丸いボタン(下に名前)を横に並べる。押すと、その丸いボタンの横に角丸の帯で
  /// 道具(アイコン + 名前)を並べ、帯の逆の端(右)に × ボタン。× か丸いボタンを押すと、種類の並びに戻る。
  Widget _toolbar(BuildContext context, PlusEditProject p) {
    final l = context.l10n;
    const accent = Color(0xFF4A90E2);
    Widget circle(String g, {required bool active, required VoidCallback onTap, Key? key}) => GestureDetector(
          key: key ?? ValueKey('exedit.genre.$g'),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            width: 56,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFF1F2023),
                  shape: BoxShape.circle,
                  border: Border.all(color: active ? accent : Colors.transparent, width: 2),
                ),
                child: Icon(_genreIcon(g), color: active ? accent : Colors.white, size: 20),
              ),
              const SizedBox(height: 2),
              Text(_genreLabel(context, g), style: RasqTypography.caption.copyWith(fontSize: 10), maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
        );
    final genre = _toolGenre;
    if (genre == null) {
      // 高さは道具を出したとき(丸いボタン 40 + 名前、上下 6)と揃える。
      return SizedBox(
        height: 68,
        child: ListView(
          key: const ValueKey('exedit.genres'),
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
          children: [
            for (final g in _toolGenres) Padding(padding: const EdgeInsets.only(right: 6), child: Center(child: circle(g, active: false, onTap: () => setState(() => _toolGenre = g)))),
          ],
        ),
      );
    }
    final tools = <_Tool>[
      ...switch (genre) {
        'object' => [
            _Tool('exedit.addFilter', Icons.tune, l.plusEditFilter, onTap: (_) => _addFilter()),
            _Tool('exedit.addShape', Icons.pie_chart_outline, l.plusEditShape, onTap: (_) => _addShape()),
            _Tool('exedit.addAudioShape', Icons.graphic_eq, l.plusEditAudioObject, onTap: (_) => _addAudioShape()),
            // 音声のアイコン・波形・シークバーをまとめて置く (D-961)。もう置いてあれば何もしない。
            if (p.objects.any((o) => o.kind == PlusEditKind.audio))
              _Tool('exedit.autoAudio', Icons.auto_awesome_mosaic_outlined, l.plusEditAudioAutoLayout, onTap: (_) => _autoAudioLayout()),
            _Tool('exedit.addGroup', Icons.layers_outlined, l.plusEditGroup, onTap: (_) => _addGroup()),
          ],
        'scene' => [
            _Tool('exedit.blur', Icons.blur_on, l.plusEditSceneBlur, active: p.blur > 0, onTap: (c) async {
              final v = await _toolMenu<double>(c, 'exedit.blur.menu', [for (final v in const [0.0, 2.0, 5.0, 10.0]) RasqDropdownItem(v == 0 ? l.plusEditBlurOff : '${v.toInt()}', v, checked: _p?.blur == v)]);
              if (v != null && _p != null) _set(_p!.copyWith(blur: v));
            }),
            _Tool('exedit.fps', Icons.speed, '${_fps}fps', onTap: (c) async {
              final v = await _toolMenu<int>(c, 'exedit.fps.menu', [for (final v in const [24, 30, 60]) RasqDropdownItem('$v fps', v, checked: _fps == v)]);
              if (v != null) setState(() => _fps = v);
            }),
          ],
        'view' => [
            _Tool('exedit.zoomOut', Icons.zoom_out, l.plusEditZoomOut, onTap: (_) => setState(() => _pxPerSec = math.max(15, _pxPerSec / 1.5))),
            _Tool('exedit.zoomIn', Icons.zoom_in, l.plusEditZoomIn, onTap: (_) => setState(() => _pxPerSec = math.min(400, _pxPerSec * 1.5))),
          ],
        _ => [
            _Tool('exedit.addVideo', Icons.movie_outlined, l.plusEditAddVideo, onTap: (_) => _addMedia(PlusEditKind.video)),
            _Tool('exedit.addAudio', Icons.music_note_outlined, l.plusEditAddAudio, onTap: (_) => _addMedia(PlusEditKind.audio)),
            _Tool('exedit.addPreset', Icons.text_fields, l.plusEditAddPreset, onTap: (_) => _addPreset()),
          ],
      },
    ];
    void back() => setState(() => _toolGenre = null);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        // 選んだ種類の丸いボタン(押すと種類の並びに戻る)。
        circle(genre, active: true, onTap: back, key: const ValueKey('exedit.genre')),
        const SizedBox(width: 6),
        // 角丸の帯の道具(狭い画面でも全部出せるよう横に送れる)+ 逆の端に ×。
        Expanded(
          child: Container(
            height: 52,
            decoration: BoxDecoration(color: const Color(0xFF1F2023), borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              Expanded(
                child: ListView(
                  key: ValueKey('exedit.tools.$genre'),
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  children: [for (final t in tools) Center(child: _ToolButton(tool: t, accent: accent))],
                ),
              ),
              IconButton(
                key: const ValueKey('exedit.tools.close'),
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                icon: const Icon(Icons.close, color: Colors.white, size: 20),
                onPressed: back,
              ),
            ]),
          ),
        ),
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
  PlusEditObject? _dragObject;

  /// 長押しのあいだに動かしたか(動かさずに離したらメニュー、D-737)。
  bool _dragMoved = false;

  /// 帯の「コピー」(空いた所の長押しで貼り付ける)。
  PlusEditObject? _clipboard;

  /// 再生位置のすぐ近く(この時間まで)の制御点を「ここの制御点」とみなす。
  static const _pointSnap = Duration(milliseconds: 300);

  /// [o] の制御点のうち、再生位置に近いもの(無ければ null)。
  double? _pointNearPlayhead(PlusEditObject o) {
    if (o.length <= Duration.zero) return null;
    final tol = _pointSnap.inMicroseconds / o.length.inMicroseconds;
    final t = (_at - o.start).inMicroseconds / o.length.inMicroseconds;
    double? best;
    for (final x in o.points) {
      if ((x - t).abs() <= tol && (best == null || (x - t).abs() < (best - t).abs())) best = x;
    }
    return best;
  }

  /// 帯の長押し(動かさずに離した)のメニュー (D-737、ユーザー指定 2026-11-27「レイヤーの帯は長押しで操作(制御点の追加(削除)
  /// ※今のタイムスタンプ地点に追加 / コピー / 削除など)」)。
  Future<void> _barMenu(BuildContext barContext, String id) async {
    final o = _p?.byId(id);
    if (o == null) return;
    final l = context.l10n;
    final inside = _at > o.start && _at < o.end;
    final near = _pointNearPlayhead(o);
    final pick = await _toolMenu<String>(barContext, 'exedit.bar.menu', [
      RasqDropdownItem(l.plusEditPointAdd, 'addPoint', enabled: inside && near == null),
      RasqDropdownItem(l.plusEditPointRemove, 'removePoint', enabled: near != null),
      RasqDropdownItem(l.plusEditCopy, 'copy'),
      RasqDropdownItem(l.plusEditDuplicate, 'duplicate'),
      RasqDropdownItem(l.plusEditRemove, 'delete', destructive: true),
    ]);
    final p = _p, cur = _p?.byId(id);
    if (pick == null || p == null || cur == null || !mounted) return;
    switch (pick) {
      case 'addPoint':
        _set(p.replace(cur.withPoint(cur.progressAt(_at), curves: _curves)));
      case 'removePoint':
        if (near != null) _set(p.replace(cur.withoutPoint(near)));
      case 'copy':
        setState(() => _clipboard = cur);
      case 'duplicate':
        // すぐ後ろに置く(同じレイヤーが埋まっていれば下へ)。
        _addAt(cur.duplicate(_newId(), start: cur.end), atLayer: cur.layer);
      case 'delete':
        _set(p.remove(cur.id));
        setState(() => _selected = null);
    }
  }

  /// 帯の無い所の長押しのメニュー (D-737、ユーザー指定 2026-11-27「帯じゃないところを長押しで操作(ペースト / グループ制御の追加など)」):
  /// 押した時刻・レイヤーに貼り付け / グループ制御 / 図形 / フィルタを置く(埋まっていれば下のレイヤーへ)。
  Future<void> _emptyMenu(BuildContext timelineContext, Offset local) async {
    if (local.dy < 24) return; // 目盛りの帯
    final l = context.l10n;
    final at = _seekTo(local.dx);
    final layer = ((local.dy - 24) / _rowH).floor();
    final box = timelineContext.findRenderObject();
    if (box is! RenderBox || !box.attached) return;
    final anchor = box.localToGlobal(local) & const Size(1, 1);
    final manager = ProviderScope.containerOf(context, listen: false).read(overlayManagerProvider);
    final pick = await manager.showDropdown<String>(id: 'exedit.empty.menu', anchor: anchor, dense: true, items: [
      RasqDropdownItem(l.plusEditPaste, 'paste', enabled: _clipboard != null),
      RasqDropdownItem(l.plusEditAddGroup, 'group'),
      RasqDropdownItem(l.plusEditAddShape, 'shape'),
      RasqDropdownItem(l.plusEditAddFilter, 'filter'),
    ]);
    if (pick == null || _p == null || !mounted) return;
    switch (pick) {
      case 'paste':
        final c = _clipboard;
        if (c != null) _addAt(c.duplicate(_newId(), start: at), atLayer: layer);
      case 'group':
        _addAt(PlusEditObject(id: _newId(), kind: PlusEditKind.group, layer: layer, start: at, length: const Duration(seconds: 3), name: l.plusEditGroup, groupLayers: 3), atLayer: layer);
      case 'shape':
        _addAt(PlusEditObject(id: _newId(), kind: PlusEditKind.shape, layer: layer, start: at, length: const Duration(seconds: 3), name: l.plusEditShape, effects: [PlusEditEffect(id: _newId(), spec: 'fan')]), atLayer: layer);
      case 'filter':
        _addAt(PlusEditObject(id: _newId(), kind: PlusEditKind.filter, layer: layer, start: at, length: const Duration(seconds: 3), name: l.plusEditFilter), atLayer: layer);
    }
  }

  Widget _timeline(BuildContext context, PlusEditProject p) {
    final scheme = Theme.of(context).colorScheme;
    final l = context.l10n;
    final width = math.max(_px(p.duration) + 240, MediaQuery.sizeOf(context).width);
    final rows = p.layerCount;
    return SingleChildScrollView(
      physics: _touchChord ? const NeverScrollableScrollPhysics() : null,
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
                child: Text(l.plusEditLayer(i + 1), style: RasqTypography.caption),
              ),
          ]),
        ),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            controller: _timelineScroll,
            physics: _touchChord ? const NeverScrollableScrollPhysics() : null,
            child: Builder(builder: (tlContext) => GestureDetector(
              key: const ValueKey('exedit.timeline'),
              behavior: HitTestBehavior.opaque,
              // 空いた所を押すと再生位置 (D-728): 指を離したときだけ(帯の長押し・ハンドルのドラッグでは動かさない)。
              onTapUp: (d) {
                if (_touchChord) return;
                setState(() {
                  _at = _seekTo(d.localPosition.dx);
                  _selected = null;
                });
              },
              // 空いた所の長押し: 貼り付け・グループ制御など (D-737)。
              onLongPressStart: (d) {
                if (!_touchChord) unawaited(_emptyMenu(tlContext, d.localPosition));
              },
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
                      onTapUp: (d) {
                        if (!_touchChord) setState(() => _at = _seekTo(d.localPosition.dx));
                      },
                      onHorizontalDragUpdate: (d) {
                        if (!_touchChord) setState(() => _at = _seekTo(d.localPosition.dx));
                      },
                    ),
                  ),
                  // グループ制御の配下 (D-750、ユーザー指定 2026-11-28「帯の配下に灰色の領域」): グループの時間 × 配下のレイヤー。
                  for (final g in p.objects)
                    if (g.kind == PlusEditKind.group)
                      Positioned(
                        left: _px(g.start),
                        top: 24 + (g.layer + 1) * _rowH,
                        width: math.max(12, _px(g.length)),
                        height: g.groupLayers * _rowH,
                        child: IgnorePointer(
                          child: Container(
                            key: ValueKey('exedit.groupArea.${g.id}'),
                            decoration: BoxDecoration(
                              color: const Color(0xFF6B7280).withValues(alpha: 0.18),
                              border: Border(
                                left: BorderSide(color: const Color(0xFF6B7280).withValues(alpha: 0.6)),
                                right: BorderSide(color: const Color(0xFF6B7280).withValues(alpha: 0.6)),
                                bottom: BorderSide(color: const Color(0xFF6B7280).withValues(alpha: 0.6)),
                              ),
                            ),
                          ),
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
            )),
          ),
        ),
      ]),
    );
  }

  Widget _bar(BuildContext context, PlusEditProject p, PlusEditObject o) {
    final scheme = Theme.of(context).colorScheme;
    final color = switch (o.kind) {
      PlusEditKind.video => const Color(0xFF4A7BD6),
      PlusEditKind.audio => const Color(0xFF3FA66B),
      PlusEditKind.filter => const Color(0xFF8E5BD0),
      PlusEditKind.shape => const Color(0xFFD08A2E),
      PlusEditKind.group => const Color(0xFF6B7280),
      PlusEditKind.image => const Color(0xFFC24F86),
      PlusEditKind.paint => const Color(0xFF2E9DB0),
      PlusEditKind.text => const Color(0xFF9A7B2E),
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
          if (_touchChord) return;
          setState(() => _selected = o.id);
          unawaited(_openPanel(o.id));
        },
        // 長押しして動かす: 横 = 時間、縦 = レイヤー。
        // 動かさずに離すと、帯のメニュー(制御点・コピー・複製・削除、D-737)。
        onLongPressStart: (d) {
          if (_touchChord) return;
          setState(() {
            _selected = o.id;
            _dragFrom = d.globalPosition;
            _dragObject = o;
            _dragMoved = false;
          });
        },
        onLongPressMoveUpdate: (d) {
          if (_touchChord) return;
          final from = _dragFrom, base = _dragObject;
          if (from == null || base == null) return;
          final delta = d.globalPosition - from;
          if (!_dragMoved && delta.distance < 6) return;
          _dragMoved = true;
          _set(_p!.move(o.id, start: base.start + _time(delta.dx), layer: base.layer + (delta.dy / _rowH).round()));
        },
        onLongPressEnd: (_) {
          final moved = _dragMoved;
          setState(() {
            _dragFrom = null;
            _dragObject = null;
            _dragMoved = false;
          });
          if (!moved && !_touchChord) unawaited(_barMenu(barContext, o.id));
        },
        child: Container(
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: color.withValues(alpha: o.kind == PlusEditKind.video && o.audioSplit ? 0.6 : 0.85),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: selected ? scheme.onSurface : Colors.transparent, width: 2),
          ),
          child: Stack(children: [
            // 制御点の印 (D-737): 帯の中の縦の線と、上の小さなひし形。選んだ帯では左右にドラッグして動かせる (D-771)。
            for (var i = 0; i < o.points.length; i++)
              Positioned(
                key: ValueKey('exedit.pointDrag.${o.id}.$i'),
                left: math.max(12, _px(o.length)) * o.points[i] - (selected ? 12 : 4),
                top: 0,
                bottom: 0,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragUpdate: !selected
                      ? null
                      : (d) {
                          if (_touchChord) return;
                          final cur = _p?.byId(o.id);
                          if (cur == null || i >= cur.points.length) return;
                          final w = math.max(12, _px(cur.length));
                          final moved = cur.movePoint(cur.points[i], cur.points[i] + d.delta.dx / w);
                          if (!identical(moved, cur)) _set(_p!.replace(moved));
                        },
                  child: SizedBox(
                    width: selected ? 24 : 8,
                    child: Center(
                      child: IgnorePointer(
                        key: ValueKey('exedit.point.${o.id}.${(o.points[i] * 1000).round()}'),
                        child: SizedBox(width: 8, child: CustomPaint(painter: _PointMarkPainter(), size: Size.infinite)),
                      ),
                    ),
                  ),
                ),
              ),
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
        onHorizontalDragUpdate: (d) {
          if (!_touchChord) onDx(d.delta.dx);
        },
        // 当たりは 24(見た目は 12 のまま、帯の端に寄せる。D-784 で広げた)。
        child: SizedBox(
          width: 24,
          child: Align(
            alignment: key.contains('.start.') ? Alignment.centerLeft : Alignment.centerRight,
            child: Container(
              width: 12,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.9), borderRadius: BorderRadius.circular(3)),
              child: Container(width: 2, height: 14, color: Colors.black54),
            ),
          ),
        ),
      );

  /// 開いているオブジェクトの FOW のオブジェクト。
  String? _panelId;

  /// 効果のノードで、パラメーターを開いているもの。
  String? _openEffect;

  /// いま見ている区間(制御点で分けた区間、D-737)。
  int _region = 0;

  /// 開き直したとき、前の FOW の後始末をしないための番号。
  int _panelGen = 0;

  String _kindLabel(BuildContext context, PlusEditKind k) {
    final l = context.l10n;
    return switch (k) {
      PlusEditKind.video => l.plusEditKindVideo,
      PlusEditKind.audio => l.plusEditKindAudio,
      PlusEditKind.filter => l.plusEditKindFilter,
      PlusEditKind.shape => l.plusEditKindShape,
      PlusEditKind.group => l.plusEditKindGroup,
      PlusEditKind.image => l.plusEditKindImage,
      PlusEditKind.paint => l.plusEditKindPaint,
      PlusEditKind.text => l.plusEditKindText,
    };
  }

  /// 図形の中身の効果(扇形など。FOW の上に、ノードでなくパラメーターで出す)。
  PlusEditEffect? _shapeEffect(PlusEditObject o) =>
      o.kind == PlusEditKind.shape ? o.effects.where((e) => _specOf(e.spec)?.kind == PlusEditEffectKind.shape).firstOrNull : null;

  /// FOW の見出し: 「扇形(図形)」「v1.mp4(動画)」。
  String _objectTitle(BuildContext context, PlusEditObject o) {
    final lang = Localizations.localeOf(context).languageCode;
    final se = _shapeEffect(o);
    final name = se != null ? (_specOf(se.spec)?.labelFor(lang) ?? se.spec) : (o.name.isEmpty ? o.kind.name : o.name);
    return context.l10n.plusEditObjectTitle(name, _kindLabel(context, o.kind));
  }

  /// オブジェクトの FOW (D-714 → D-728 → D-738): 下から出る FOW。見出しは「扇形(図形)」のように。動かすとすぐ効き、
  /// 「キャンセル」= 開いたときに戻す / 「OK」= そのまま(FOW の作法)。分離・削除は押した時点で確定して閉じる。
  /// 開いたまま別の帯を押すと、いまの中身はそのまま(OK と同じ)で、その帯の FOW に開き直す。
  Future<void> _openPanel(String id) async {
    final manager = ProviderScope.containerOf(context, listen: false).read(overlayManagerProvider);
    final o0 = _p?.byId(id);
    if (o0 == null) return;
    final l = context.l10n;
    final gen = ++_panelGen;
    final before = _p;
    var committed = false;
    setState(() {
      _panelId = id;
      // 最初の効果のノードは開いておく(図形の中身は上に出すので、その次)。
      final se = _shapeEffect(o0);
      _openEffect = o0.effects.where((e) => e != se).firstOrNull?.id;
      _region = o0.segmentAt(o0.progressAt(_at));
    });
    final spec = FowSpec(title: _objectTitle(context, o0), cancelText: l.plusEditCancel, confirmText: l.plusEditOk, confirmMode: FowConfirmMode.confirm, initialHeightFactor: 0.5, maxWidth: 640);
    final unplace = _placeFow(spec, objectId: id);
    final ok = await manager.showFow<bool>(
      id: 'exedit.object',
      spec: spec,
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
    unplace();
    if (!mounted || gen != _panelGen) return;
    setState(() => _panelId = null);
    if (ok != true && !committed && before != null) _set(before);
  }

  Widget _slider(String key, String label, double value, double min, double max, ValueChanged<double> onChanged) => Row(children: [
        SizedBox(width: 96, child: Text(label, style: RasqTypography.caption)),
        Expanded(child: Slider(key: ValueKey('exedit.$key'), value: value.clamp(min, max).toDouble(), min: min, max: max, onChanged: onChanged)),
        SizedBox(width: 44, child: Text(value.toStringAsFixed(2), style: RasqTypography.caption)),
      ]);

  /// 区間を移る (D-738、ユーザー指定 2026-11-27「次の制御点分割区間に移動するボタンと、視覚的な分割具合のインジケーター」):
  /// 再生位置もその区間の始まりへ。
  void _goRegion(PlusEditObject o, int i) {
    final k = i.clamp(0, o.segmentCount - 1);
    final (t0, _) = o.segmentBounds(k);
    setState(() {
      _region = k;
      _at = o.start + Duration(microseconds: (o.length.inMicroseconds * t0).round());
    });
    _rev.value++;
  }

  /// 区間の行: 前へ・分割のインジケーター(いまの区間を強調)・「区間 n / N」・次へ。制御点が無ければ出さない。
  Widget _regionBar(BuildContext context, PlusEditObject o) {
    final scheme = Theme.of(context).colorScheme;
    final l = context.l10n;
    final i = _region.clamp(0, o.segmentCount - 1);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(children: [
        IconButton(key: const ValueKey('exedit.region.prev'), icon: const Icon(Icons.chevron_left), tooltip: l.plusEditRegionPrev, visualDensity: VisualDensity.compact, onPressed: i > 0 ? () => _goRegion(o, i - 1) : null),
        Expanded(
          child: Row(key: const ValueKey('exedit.region.indicator'), children: [
            for (var k = 0; k < o.segmentCount; k++)
              () {
                final (t0, t1) = o.segmentBounds(k);
                return Expanded(
                  flex: math.max(1, ((t1 - t0) * 1000).round()),
                  child: GestureDetector(
                    onTap: () => _goRegion(o, k),
                    child: Container(
                      key: ValueKey('exedit.region.seg$k'),
                      height: 8,
                      margin: const EdgeInsets.symmetric(horizontal: 1),
                      decoration: BoxDecoration(color: k == i ? scheme.primary : scheme.outlineVariant, borderRadius: BorderRadius.circular(4)),
                    ),
                  ),
                );
              }(),
          ]),
        ),
        const SizedBox(width: 6),
        Text(l.plusEditRegion(i + 1, o.segmentCount), key: const ValueKey('exedit.region.label'), style: RasqTypography.caption),
        IconButton(key: const ValueKey('exedit.region.next'), icon: const Icon(Icons.chevron_right), tooltip: l.plusEditRegionNext, visualDensity: VisualDensity.compact, onPressed: i < o.segmentCount - 1 ? () => _goRegion(o, i + 1) : null),
      ]),
    );
  }

  /// 選んだオブジェクトの中身。
  Widget _panel(BuildContext context, PlusEditProject p, PlusEditObject o, {required VoidCallback close}) {
    final l = context.l10n;
    void put(PlusEditObject next) => _set(p.replace(next));
    final maxLen = (o.sourceLength != null ? Duration(microseconds: ((o.sourceLength! - o.sourceIn).inMicroseconds / o.speed).floor()) : const Duration(seconds: 60)).inMilliseconds / 1000;
    final se = _shapeEffect(o);
    return Material(
      type: MaterialType.transparency,
      child: ListView(key: const ValueKey('exedit.panel'), padding: const EdgeInsets.fromLTRB(12, 4, 12, 24), children: [
          Row(children: [
            Expanded(child: Text(o.name.isEmpty ? o.kind.name : o.name, style: RasqTypography.bodySmall.copyWith(fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis)),
            if (o.kind == PlusEditKind.video && !o.audioSplit)
              TextButton.icon(key: const ValueKey('exedit.splitAudio'), icon: const Icon(Icons.call_split, size: 18), label: Text(l.plusEditSplitAudio), onPressed: () {
                _set(p.splitAudio(o.id, newId: _newId()));
                close();
              }),
            IconButton(key: const ValueKey('exedit.delete'), icon: const Icon(Icons.delete_outline), tooltip: l.plusEditDelete, onPressed: () {
              _set(p.remove(o.id));
              setState(() => _selected = null);
              close();
            }),
          ]),
          if (o.points.isNotEmpty) _regionBar(context, o),
          // 図形の中身(扇形など)のパラメーターは上に(ノードにしない)。
          // 図形の種類 (D-749): 押すと、同じ名前のパラメーターを引き継いで替える。
          if (se != null) _shapePicker(context, o, se),
          if (se != null) ..._paramRows(context, o, se),
          _slider('length', l.plusEditLength, o.length.inMilliseconds / 1000, 0.1, math.max(0.1, maxLen), (v) {
            final len = Duration(milliseconds: (v * 1000).round());
            if (p.isFree(o.layer, o.start, len, except: o.id)) put(o.copyWith(length: len));
          }),
          if (o.kind != PlusEditKind.filter && o.sourceLength != null)
            _slider('in', l.plusEditSourceIn, o.sourceIn.inMilliseconds / 1000, 0, math.max(0.0, (o.sourceLength! - o.sourceSpan).inMilliseconds / 1000), (v) => put(o.copyWith(sourceIn: Duration(milliseconds: (v * 1000).round())))),
          // 既定のパラメーター (D-744): 効果と同じ行(トランジション・制御点の区間)。再生速度・音量・グループのレイヤー数は値だけ。
          ..._paramRowsFor(context, o, null, _baseSpecs(context, o), (ps) => o.param(ps.name)),
          // 速さを変化させている間は、この音を書き出さない (D-745)。
          if (o.speedAnimated && (o.kind == PlusEditKind.audio || (o.kind == PlusEditKind.video && !o.audioSplit)))
            Padding(
              key: const ValueKey('exedit.speed.noAudio'),
              padding: const EdgeInsets.only(left: 4, bottom: 4),
              child: Text(l.plusEditSpeedAnimatedNoAudio, style: RasqTypography.caption.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ),
          if (o.kind == PlusEditKind.video) ...[
            SwitchListTile(
              key: const ValueKey('exedit.chroma'),
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(l.plusEditChromaKey, style: RasqTypography.caption),
              value: o.chromaKey != null,
              onChanged: (v) => put(v ? o.copyWith(chromaKey: const Color(0xFF00B140)) : o.copyWith(clearChromaKey: true)),
            ),
          ],
          if (o.isVisual || o.kind == PlusEditKind.group) ..._effectsSection(context, p, o, put, skip: se),
        ]),
    );
  }

  /// 変化のしかたの名前。
  String _curveLabel(BuildContext context, String c) {
    final l = context.l10n;
    return switch (c) {
      'linear' => l.plusEditCurveLinear,
      'accel' => l.plusEditCurveAccel,
      'decel' => l.plusEditCurveDecel,
      'easeIn' => l.plusEditCurveEaseIn,
      'easeOut' => l.plusEditCurveEaseOut,
      'easeInOut' => l.plusEditCurveEaseInOut,
      _ => c.split('/').last,
    };
  }

  /// 変化のしかたの説明(組み込み)。プラグインのものは null。
  String? _curveDescription(BuildContext context, String c) {
    final l = context.l10n;
    return switch (c) {
      'linear' => l.plusEditCurveDescLinear,
      'accel' => l.plusEditCurveDescAccel,
      'decel' => l.plusEditCurveDescDecel,
      'easeIn' => l.plusEditCurveDescEaseIn,
      'easeOut' => l.plusEditCurveDescEaseOut,
      'easeInOut' => l.plusEditCurveDescEaseInOut,
      _ => null,
    };
  }

  /// 変化のしかたの作り手(組み込み = RASQ、プラグイン = その id)。
  static String _curveAuthor(String c) => plusEditBuiltinCurves.contains(c) ? 'RASQ' : (c.contains('/') ? c.substring(0, c.lastIndexOf('/')).replaceFirst('plugin:', '') : c);

  static IconData _effectIcon(PlusEditEffectSpec? sp) => switch (sp?.kind) {
        PlusEditEffectKind.transform => Icons.open_with,
        PlusEditEffectKind.shape => Icons.category_outlined,
        _ => Icons.auto_awesome_outlined,
      };

  /// 数の見せ方(整数のパラメーターは整数。幅の狭いものは小数 2 桁、ほかは 1 桁)。
  static String _fmt(PlusEditParamSpec ps, double v) {
    if (ps.integer) return '${v.round()}';
    return v.toStringAsFixed(ps.max - ps.min <= 2 ? 2 : 1);
  }

  /// いまの中身で、オブジェクト [objectId] の効果 [effectId] のパラメーター [name] を変える(FOW を重ねても古い中身を使わない)。
  /// [effectId] が null ならオブジェクトの既定のパラメーター(透明度・位置など、D-744)。
  /// 画素で見せている宣言の、見せる値 → 持つ値の倍率 (D-781)。
  double _pxK(PlusEditParamSpec ps) => ps.shownInPixels && _p != null ? ps.pxFactor(_p!.canvas) : 1;

  void _editParam(String objectId, String? effectId, PlusEditParamSpec ps, PlusEditParam Function(PlusEditParam cur, PlusEditObject o) f) {
    final p = _p, o = _p?.byId(objectId);
    if (p == null || o == null) return;
    // 画素で見せている値 (D-781): 画素で渡して画素で受け取り、持つ値(割合)に戻す。
    final k = _pxK(ps);
    if (k != 1) {
      final inner = f;
      f = (c, x) => inner(c.scaledBy(k), x).scaledBy(1 / k);
    }
    if (effectId == null) {
      final next = f(o.param(ps.name), o);
      if (ps.name == 'speed') {
        // 再生速度は分離した相手(動画 ⇄ 音声)も同じ速さに (D-714)。変化させるなら両方に同じ変化 (D-745)。
        var q = p.setSpeed(o.id, next.start);
        if (o.linkId != null) q = q.setSpeed(o.linkId!, next.start);
        for (final id in [o.id, ?o.linkId]) {
          final x = q.byId(id);
          if (x != null) q = q.replace(x.withProp('speed', next));
        }
        _set(q);
        return;
      }
      _set(p.replace(o.withProp(ps.name, next)));
      return;
    }
    final e = o.effects.where((x) => x.id == effectId).firstOrNull;
    if (e == null) return;
    final before = e.params[ps.name] ?? PlusEditParam(ps.value / k);
    final next = f(before, o);
    var edited = e.withParam(ps.name, next);
    // 縦横比の固定 (D-757): 横幅 / 高さを変えたら、もう一方も同じ割合で(始め・制御点・終わりごと)。
    final sp = _specOf(e.spec);
    if ((ps.name == 'width' || ps.name == 'height') && (e.params['aspectLock']?.start ?? 0) >= 0.5 && sp != null) {
      final otherName = ps.name == 'width' ? 'height' : 'width';
      final os = sp.param(otherName);
      if (os != null) {
        final other = e.params[otherName] ?? PlusEditParam(os.value);
        double k(double a, double b) => a.abs() < 1e-9 ? 1 : b / a;
        double scale(double v, double ratio) => (v * ratio).clamp(os.min, os.max).toDouble();
        edited = edited.withParam(
          otherName,
          other.copyWith(
            start: scale(other.start, k(before.start, next.start)),
            end: scale(other.end, k(before.end, next.end)),
            mids: [
              for (var i = 0; i < other.mids.length; i++)
                PlusEditKey(other.mids[i].t, scale(other.mids[i].value, i < before.mids.length && i < next.mids.length ? k(before.mids[i].value, next.mids[i].value) : 1), curve: other.mids[i].curve),
            ],
          ),
        );
      }
    }
    _set(p.replace(o.withEffect(edited)));
  }

  PlusEditParam? _paramOf(String objectId, String? effectId, PlusEditParamSpec ps) {
    final o = _p?.byId(objectId);
    if (o == null) return null;
    final k = _pxK(ps);
    if (effectId == null) return o.param(ps.name).scaledBy(k);
    final e = o.effects.where((x) => x.id == effectId).firstOrNull;
    return e == null ? null : (e.params[ps.name] ?? PlusEditParam(ps.value / k)).scaledBy(k);
  }

  /// 図形の種類を選ぶ行 (D-749): 扇形 / 角丸ドーナツ / 多角形 / 多角星 / 3D。替えると同じ名前のパラメーターを引き継ぐ。
  Widget _shapePicker(BuildContext context, PlusEditObject o, PlusEditEffect se) {
    final lang = Localizations.localeOf(context).languageCode;
    return SizedBox(
      height: 44,
      child: SingleChildScrollView(
        key: const ValueKey('exedit.shapeTypes'),
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          // 音声のオブジェクト (D-947) は音声のものどうし、図形は図形どうしで替える。
          for (final id in plusEditIsAudioShape(se.spec) ? plusEditAudioShapeIds : plusEditShapeIds)
            if (_specOf(id) case final sp?)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  key: ValueKey('exedit.shapeType.$id'),
                  label: Text(sp.labelFor(lang), style: RasqTypography.caption),
                  selected: se.spec == id,
                  onSelected: (_) {
                    if (se.spec == id) return;
                    final p = _p, cur = _p?.byId(o.id);
                    final e = cur?.effects.where((x) => x.id == se.id).firstOrNull;
                    if (p == null || cur == null || e == null) return;
                    final next = PlusEditEffect(id: e.id, spec: id, enabled: e.enabled, params: {for (final kv in e.params.entries) if (sp.param(kv.key) != null) kv.key: kv.value});
                    _set(p.replace(cur.withEffect(next)));
                  },
                ),
              ),
        ]),
      ),
    );
  }

  /// 色を HSV ⇄ RGB に切り替える (D-749): 3 つのスライダー(本体と光源)の値を、始め・制御点・終わりごとに写しかえる。
  void _toggleColorMode(String objectId, String effectId, bool rgb) {
    final p = _p, o = _p?.byId(objectId);
    final e = o?.effects.where((x) => x.id == effectId).firstOrNull;
    final sp = e == null ? null : _specOf(e.spec);
    if (p == null || o == null || e == null || sp == null) return;
    final params = {...e.params};
    for (final triple in plusEditColorTriples) {
      final specs = [for (final n in triple) sp.param(n)];
      if (specs.any((x) => x == null)) continue;
      final cur = [for (final ps in specs) params[ps!.name] ?? PlusEditParam(ps.value)];
      final template = cur.where((x) => x.animated).firstOrNull;
      final ts = [0.0, for (final k in template?.mids ?? const <PlusEditKey>[]) k.t, 1.0];
      final conv = [
        for (final t in ts)
          () {
            final v = [for (final c in cur) c.valueAt(t, curves: _curves)];
            return rgb ? plusEditHsvToRgb(v[0], v[1], v[2]) : plusEditRgbToHsv(v[0], v[1], v[2]);
          }(),
      ];
      double pick((double, double, double) t, int i) => switch (i) { 0 => t.$1, 1 => t.$2, _ => t.$3 };
      for (var i = 0; i < 3; i++) {
        final name = specs[i]!.name;
        if (template == null) {
          params[name] = PlusEditParam(pick(conv.first, i));
        } else {
          params[name] = PlusEditParam(
            pick(conv.first, i),
            end: pick(conv.last, i),
            animated: true,
            curve: template.curve,
            mids: [for (var k = 0; k < template.mids.length; k++) PlusEditKey(template.mids[k].t, pick(conv[k + 1], i), curve: template.mids[k].curve)],
          );
        }
      }
    }
    params['colorMode'] = PlusEditParam(rgb ? 1 : 0);
    _set(p.replace(o.withEffect(e.copyWith(params: params))));
  }

  /// 変化させられない既定のパラメーター(音量は合成で決まるので時間で変えられない。速さは D-745 から変化させられる)。
  static const _fixedProps = {'volume', 'groupLayers'};

  /// オブジェクトの既定のパラメーター (D-744): 種類ごと。長さと素材の開始位置は今まで通りのスライダー。
  List<PlusEditParamSpec> _baseSpecs(BuildContext context, PlusEditObject o) {
    final l = context.l10n;
    final lang = Localizations.localeOf(context).languageCode;
    PlusEditParamSpec sp(String name, String label, double min, double max, {bool integer = false, String? px}) =>
        PlusEditParamSpec(name, label: {lang: label}, min: min, max: max, value: o.baseValue(name), integer: integer, px: px);
    return [
      if (o.canChangeSpeed) sp('speed', l.plusEditSpeed, 0.25, 4),
      if (o.isVisual) sp('opacity', l.plusEditOpacity, 0, 1),
      // 絵 (D-767): 通常の編集から持ってきた小さいもの(絵文字など)も扱えるよう、大きさは 0.01 から。
      if (o.kind == PlusEditKind.image || o.isVector) ...[
        sp('scale', l.plusEditScale, 0.01, 2),
        sp('x', l.plusEditX, -1, 1, px: 'w'),
        sp('y', l.plusEditY, -1, 1, px: 'h'),
        sp('rotation', l.plusEditRotation, -180, 180),
      ],
      if (o.kind == PlusEditKind.video) ...[
        sp('scale', l.plusEditScale, 0.1, 2),
        sp('x', l.plusEditX, -1, 1, px: 'w'),
        sp('y', l.plusEditY, -1, 1, px: 'h'),
      ],
      if (o.kind == PlusEditKind.audio || (o.kind == PlusEditKind.video && !o.audioSplit)) sp('volume', l.plusEditVolume, 0, 2),
      if (o.kind == PlusEditKind.filter) ...[
        sp('brightness', l.plusEditBrightness, -1, 1),
        sp('contrast', l.plusEditContrast, -1, 1),
        sp('saturation', l.plusEditSaturation, -1, 1),
      ],
      if (o.kind == PlusEditKind.group) sp('groupLayers', l.plusEditGroupLayers, 1, 10, integer: true),
    ];
  }

  /// パラメーターの行 (D-738、ユーザー指定 2026-11-27 のスケッチ): 名前・スライダー(変化させるなら、いまの区間の始まりと終わりの
  /// 2 つのつまみ)・値のボタン(点 = 変化させる〔橙〕/ させない〔灰〕、「始まり→終わり」)。ボタンを押すとトランジションの FOW。
  List<Widget> _paramRows(BuildContext context, PlusEditObject o, PlusEditEffect e) {
    final sp = _specOf(e.spec);
    return _paramRowsFor(context, o, e.id, sp?.params ?? const <PlusEditParamSpec>[], (ps) => e.params[ps.name] ?? PlusEditParam(ps.value));
  }

  /// パラメーターの行の本体。[effectId] が null ならオブジェクトの既定のパラメーター(キーは `exedit.<名前>`、D-744)。
  List<Widget> _paramRowsFor(BuildContext context, PlusEditObject o, String? effectId, List<PlusEditParamSpec> specs, PlusEditParam Function(PlusEditParamSpec) current) {
    final lang = Localizations.localeOf(context).languageCode;
    // 色を RGB で指定しているか (D-749): 3 つのスライダーを R / G / B に。
    final modeSpec = specs.where((x) => x.toggle && x.name == 'colorMode').firstOrNull;
    final rgb = modeSpec != null && current(modeSpec).start >= 0.5;
    bool isChannel(String n) => plusEditColorTriples.any((t) => t.contains(n));
    // 出す条件 (D-757): 多角形の大きさの指定(横幅 / 高さ ⇄ 縦横比 + 半径)で出すものを替える。
    double valueOf(String name) {
      final s = specs.where((x) => x.name == name).firstOrNull;
      return s == null ? 0 : current(s).start;
    }

    final shown = [for (final ps in specs) if (ps.visibleWith(valueOf)) ps];
    return [
      for (final ps0 in shown)
        () {
          if (ps0.toggle) {
            final on = current(ps0).start >= 0.5;
            final key = effectId == null ? 'exedit.${ps0.name}' : 'exedit.param.$effectId.${ps0.name}';
            void set(bool v) {
              if (effectId == null) return;
              if (ps0.name == 'colorMode') {
                _toggleColorMode(o.id, effectId, v);
              } else {
                _editParam(o.id, effectId, ps0, (_, _) => PlusEditParam(v ? 1 : 0));
              }
            }

            if (ps0.button) {
              // 縦横比の固定 (D-757): スイッチでなく、鍵のボタン。
              final scheme = Theme.of(context).colorScheme;
              return Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: ValueKey(key),
                  onPressed: effectId == null ? null : () => set(!on),
                  icon: Icon(on ? Icons.lock : Icons.lock_open, size: 18, color: on ? scheme.primary : scheme.onSurfaceVariant),
                  label: Text(ps0.labelFor(lang), style: RasqTypography.caption.copyWith(fontWeight: FontWeight.w700, color: on ? scheme.primary : scheme.onSurfaceVariant)),
                ),
              );
            }
            final onText = ps0.onLabelFor(lang), offText = ps0.offLabelFor(lang);
            if (onText != null && offText != null) {
              // 「RGB {スイッチ} HSV」(D-757): 選んでいない側は薄く。スイッチは右に倒すと右の名前。
              final scheme = Theme.of(context).colorScheme;
              final leftText = ps0.onLeft ? onText : offText, rightText = ps0.onLeft ? offText : onText;
              final right = ps0.onLeft ? !on : on;
              TextStyle side(bool active) => RasqTypography.caption.copyWith(fontWeight: FontWeight.w700, color: active ? scheme.onSurface : scheme.onSurface.withValues(alpha: 0.35));
              return Row(key: ValueKey('$key.row'), children: [
                SizedBox(width: 88, child: Text(ps0.labelFor(lang), style: RasqTypography.caption.copyWith(fontWeight: FontWeight.w700), maxLines: 2, overflow: TextOverflow.ellipsis)),
                Flexible(child: Text(leftText, key: ValueKey('$key.left'), style: side(!right), textAlign: TextAlign.end, maxLines: 2)),
                Switch(key: ValueKey(key), value: right, onChanged: effectId == null ? null : (v) => set(ps0.onLeft ? !v : v)),
                Flexible(child: Text(rightText, key: ValueKey('$key.right'), style: side(right), maxLines: 2)),
              ]);
            }
            return SwitchListTile(
              key: ValueKey(key),
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(ps0.labelFor(lang), style: RasqTypography.caption.copyWith(fontWeight: FontWeight.w700)),
              value: on,
              onChanged: effectId == null ? null : set,
            );
          }
          final psStored = rgb && isChannel(ps0.name) ? plusEditRgbSpecFor(ps0) : ps0;
          // 画面の大きさを基準にした値は画素で見せる (D-781)。
          final ps = _p == null ? psStored : psStored.inPixels(_p!.canvas);
          final cur = current(psStored).scaledBy(_pxK(ps));
          double snap(double v) => ps.integer ? v.roundToDouble() : v;
          final segs = cur.segments;
          final i = cur.animated ? _region.clamp(0, segs.length - 1) : 0;
          final s = segs[i];
          final fixed = effectId == null && _fixedProps.contains(ps.name);
          final key = effectId == null ? 'exedit.${ps.name}' : 'exedit.param.$effectId.${ps.name}';
          final Widget slider;
          if (cur.animated) {
            final up = s.from <= s.to;
            final lo = math.min(s.from, s.to).clamp(ps.min, ps.max).toDouble(), hi = math.max(s.from, s.to).clamp(ps.min, ps.max).toDouble();
            slider = RangeSlider(
              key: ValueKey(key),
              values: RangeValues(lo, hi),
              min: ps.min,
              max: ps.max,
              onChanged: (r) => _editParam(o.id, effectId, ps, (c, _) => c.withSegment(i, from: snap(up ? r.start : r.end), to: snap(up ? r.end : r.start))),
            );
          } else {
            slider = Slider(key: ValueKey(key), value: cur.start.clamp(ps.min, ps.max).toDouble(), min: ps.min, max: ps.max, onChanged: (v) => _editParam(o.id, effectId, ps, (c, _) => c.copyWith(start: snap(v), end: snap(v))));
          }
          return Row(key: ValueKey('$key.row'), children: [
            SizedBox(width: 88, child: Text(ps.labelFor(lang), style: RasqTypography.caption.copyWith(fontWeight: FontWeight.w700), maxLines: 2, overflow: TextOverflow.ellipsis)),
            Expanded(child: slider),
            _ValueButton(
              key: ValueKey('$key.value'),
              animated: cur.animated,
              text: cur.animated ? '${_fmt(ps, s.from)}→${_fmt(ps, s.to)}' : _fmt(ps, cur.start),
              onPressed: () => _openValueFow(o.id, effectId, ps, fixed: fixed),
            ),
          ]);
        }(),
    ];
  }

  /// 「効果を追加」の検索 FOW (D-731 → D-738、ユーザー指定 2026-11-27「ノード検索 FOW に準拠」): ノードの検索と同じ形
  /// (検索欄 + 種類のチップ + タイル〔アイコン・名前・作り手・説明〕)。押すと足して閉じる。
  Future<void> _openEffectSearch(String objectId) async {
    final manager = ProviderScope.containerOf(context, listen: false).read(overlayManagerProvider);
    final l = context.l10n;
    final lang = Localizations.localeOf(context).languageCode;
    final kind = _p?.byId(objectId)?.kind;
    final allowed = {PlusEditEffectKind.transform, PlusEditEffectKind.pixel, if (kind == PlusEditKind.shape) PlusEditEffectKind.shape};
    final query = TextEditingController();
    var genre = 'all';
    var expanded = true;
    String kindLabel(PlusEditEffectKind k) => switch (k) { PlusEditEffectKind.transform => l.plusEditEffectKindTransform, PlusEditEffectKind.pixel => l.plusEditEffectKindPixel, PlusEditEffectKind.shape => l.plusEditEffectKindShape };
    final spec = FowSpec(title: l.plusEditAddEffect, cancelText: l.plusEditCancel, initialHeightFactor: 0.6, maxWidth: 640);
    final unplace = _placeFow(spec, objectId: objectId);
    try {
      final picked = await manager.showFow<String>(
        id: 'exedit.effectSearch',
        spec: spec,
        builder: (ctx, handle) => StatefulBuilder(builder: (ctx, setLocal) => ListenableBuilder(listenable: query, builder: (ctx, _) {
          final q = query.text.trim().toLowerCase();
          final genres = <(String, String)>[
            ('all', l.plusEditEffectAll),
            ('transform', l.plusEditEffectKindTransform),
            ('pixel', l.plusEditEffectKindPixel),
            if (allowed.contains(PlusEditEffectKind.shape)) ('shape', l.plusEditEffectKindShape),
            if (_pluginSpecs.isNotEmpty) ('plugin', l.plusEditEffectKindPlugin),
          ];
          final hits = [
            for (final sp in _specs)
              // グループ制御だけの効果(移動・色域オーバーライド、D-750)はグループにだけ。
              if (allowed.contains(sp.kind) && (!sp.groupOnly || kind == PlusEditKind.group) &&
                  (genre == 'all' || (genre == 'plugin' ? sp.pluginId != null : sp.kind.name == genre)) &&
                  (q.isEmpty || sp.labelFor(lang).toLowerCase().contains(q) || sp.id.toLowerCase().contains(q) || (sp.pluginId ?? '').toLowerCase().contains(q)))
                sp,
          ];
          return Material(
            type: MaterialType.transparency,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(RasqSpacing.sm, 6, RasqSpacing.sm, 6),
                child: KeyedSubtree(
                  key: const ValueKey('exedit.effectSearch'),
                  child: RasqExpandableSearchBox(
                    expanded: expanded,
                    controller: query,
                    hintText: l.plusEditEffectSearchHint,
                    onDropdownTap: () => setLocal(() => expanded = !expanded),
                    onClear: query.text.isEmpty ? null : () => setLocal(query.clear),
                    genreChips: [
                      for (final (id, label) in genres) RasqFilterChipItem(label: label, selected: genre == id, onTap: () => setLocal(() => genre = id)),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: hits.isEmpty
                    ? RasqEmptyView(title: l.plusEditEffectNone)
                    : ListView.separated(
                        itemCount: hits.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (ctx, i) {
                          final sp = hits[i];
                          return RasqPluginTile(
                            key: ValueKey('exedit.pick.${sp.id}'),
                            icon: _effectIcon(sp),
                            title: sp.labelFor(lang),
                            subtitle: sp.pluginId ?? 'RASQ',
                            description: kindLabel(sp.kind),
                            chevron: false,
                            onTap: () => handle.close(result: sp.id),
                          );
                        },
                      ),
              ),
            ]),
          );
        })),
      );
      if (picked == null || !mounted) return;
      final p = _p, o = _p?.byId(objectId);
      if (p == null || o == null) return;
      final e = PlusEditEffect(id: _newId(), spec: picked);
      _openEffect = e.id; // 足したものはパラメーターを開いておく
      _set(p.replace(o.copyWith(effects: [...o.effects, e])));
    } finally {
      unplace();
      query.dispose();
    }
  }

  /// トランジションの FOW (D-732 → D-738、ユーザー指定 2026-11-27 のスケッチ): 上に「始まりの値 /〇 トランジション / 終わりの値」、
  /// 下にトランジション(変化のしかた)の一覧(組み込み = RASQ、プラグインのカーブ)。いまの区間を変える。「変化なし」で固定の値に。
  /// 入れるとすぐ効き、キャンセル = 開いたときに戻す / OK = そのまま。
  Future<void> _openValueFow(String objectId, String? effectId, PlusEditParamSpec ps, {bool fixed = false}) async {
    final manager = ProviderScope.containerOf(context, listen: false).read(overlayManagerProvider);
    final l = context.l10n;
    final lang = Localizations.localeOf(context).languageCode;
    final before = _p;
    final query = TextEditingController();
    final from = TextEditingController(), to = TextEditingController();
    var searching = false;
    int seg() {
      final cur = _paramOf(objectId, effectId, ps);
      return cur == null || !cur.animated ? 0 : _region.clamp(0, cur.segments.length - 1);
    }

    void fill() {
      final cur = _paramOf(objectId, effectId, ps);
      if (cur == null) return;
      final s = cur.segments[seg()];
      from.text = _fmt(ps, cur.animated ? s.from : cur.start);
      to.text = _fmt(ps, cur.animated ? s.to : cur.start);
    }

    double? num(String text) {
      final v = double.tryParse(text.trim());
      if (v == null) return null;
      // 角度などは手で打てばスライダーの範囲を超えられる(int16 ÷ 10 = ±3276.7、0.1 刻み、D-749)。
      final lim = ps.typedLimit;
      var c = v.clamp(lim == null ? ps.min : -lim, lim ?? ps.max).toDouble();
      if (lim != null) c = (c * 10).roundToDouble() / 10;
      return ps.integer ? c.roundToDouble() : c;
    }

    fill();
    final spec = FowSpec(title: fixed ? ps.labelFor(lang) : l.plusEditTransition, cancelText: l.plusEditCancel, confirmText: l.plusEditOk, confirmMode: FowConfirmMode.confirm, initialHeightFactor: fixed ? 0.3 : 0.6, maxWidth: 640);
    final unplace = _placeFow(spec, objectId: objectId);
    try {
      final ok = await manager.showFow<bool>(
        id: 'exedit.value',
        spec: spec,
        builder: (ctx, _) => ValueListenableBuilder<int>(
          valueListenable: _rev,
          builder: (ctx, _, _) => StatefulBuilder(builder: (ctx, setLocal) => ListenableBuilder(listenable: query, builder: (ctx, _) {
            final cur = _paramOf(objectId, effectId, ps);
            if (cur == null) return const SizedBox.shrink();
            final scheme = Theme.of(ctx).colorScheme;
            final i = seg();
            final s = cur.segments[i];
            final o = _p?.byId(objectId);
            Widget field(String key, TextEditingController c, {required bool enabled, required ValueChanged<double> onValue}) => Expanded(
                  child: TextField(
                    key: ValueKey('exedit.value.$key'),
                    controller: c,
                    enabled: enabled,
                    textAlign: TextAlign.center,
                    style: RasqTypography.title,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                    onChanged: (t) {
                      final v = num(t);
                      if (v != null) onValue(v);
                    },
                    decoration: const InputDecoration(isDense: true),
                  ),
                );
            final q = query.text.trim().toLowerCase();
            final curves = [
              for (final c in [...plusEditBuiltinCurves, ..._curves.keys])
                if (q.isEmpty || c.toLowerCase().contains(q) || _curveLabel(ctx, c).toLowerCase().contains(q)) c,
            ];
            void pickCurve(String? c) => _editParam(objectId, effectId, ps, (p, obj) {
                  if (c == null) return p.copyWith(animated: false, end: p.start, mids: const []);
                  final base = p.animated ? p : p.copyWith(animated: true, end: p.start).syncedTo(obj.points, curves: _curves);
                  return base.withSegment(i, curve: c);
                });
            Widget tile({required Key key, required String? curve, required String title, required String subtitle, String? description}) {
              final selected = curve == null ? !cur.animated : (cur.animated && s.curve == curve);
              return Container(
                color: selected ? scheme.primary.withValues(alpha: 0.08) : null,
                child: RasqPluginTile(
                  key: key,
                  leading: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: selected ? scheme.primary : Colors.transparent, width: 2),
                    ),
                    child: CustomPaint(painter: _CurvePainter(curve, _curves, scheme.primary)),
                  ),
                  title: title,
                  subtitle: subtitle,
                  description: description,
                  chevron: false,
                  onTap: () {
                    pickCurve(curve);
                    fill();
                  },
                ),
              );
            }

            return Material(
              type: MaterialType.transparency,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Row(children: [
                    field('from', from, enabled: true, onValue: (v) => _editParam(objectId, effectId, ps, (p, _) => p.animated ? p.withSegment(i, from: v) : p.copyWith(start: v, end: v))),
                    // 値だけのパラメーター(音量など、D-744)はトランジションを出さない。
                    if (!fixed) ...[
                    const SizedBox(width: 8),
                    // 〇 トランジション(押すと探す欄)。
                    OutlinedButton.icon(
                      key: const ValueKey('exedit.value.curveButton'),
                      style: OutlinedButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), side: BorderSide(color: scheme.onSurface, width: 1.5)),
                      icon: Icon(cur.animated ? Icons.radio_button_checked : Icons.radio_button_unchecked, size: 18),
                      label: Text(cur.animated ? _curveLabel(ctx, s.curve) : l.plusEditTransitionPick, maxLines: 1, overflow: TextOverflow.ellipsis),
                      onPressed: () => setLocal(() => searching = !searching),
                    ),
                    const SizedBox(width: 8),
                    field('to', to, enabled: cur.animated, onValue: (v) => _editParam(objectId, effectId, ps, (p, _) => p.withSegment(i, to: v))),
                    ],
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    [ps.labelFor(lang), '${_fmt(ps, ps.min)} 〜 ${_fmt(ps, ps.max)}', if (ps.typedLimit != null) l.plusEditTypedRange(ps.typedLimit!.toStringAsFixed(1)), if (cur.animated && o != null && o.points.isNotEmpty) l.plusEditRegion(i + 1, o.segmentCount)].join(' · '),
                    style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ),
                if (searching && !fixed)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(RasqSpacing.sm, 6, RasqSpacing.sm, 0),
                    child: RasqExpandableSearchBox(key: const ValueKey('exedit.value.curveSearch'), expanded: false, controller: query, hintText: l.plusEditCurveSearchHint, onClear: query.text.isEmpty ? null : () => setLocal(query.clear)),
                  ),
                const Divider(height: 12),
                if (!fixed)
                Expanded(
                  child: ListView(children: [
                    if (q.isEmpty) tile(key: const ValueKey('exedit.curve.none'), curve: null, title: l.plusEditNoTransition, subtitle: 'RASQ', description: l.plusEditNoTransitionDesc),
                    for (final c in curves) tile(key: ValueKey('exedit.curve.$c'), curve: c, title: _curveLabel(ctx, c), subtitle: _curveAuthor(c), description: _curveDescription(ctx, c)),
                  ]),
                ),
              ]),
            );
          })),
        ),
      );
      if (mounted && ok != true && before != null) _set(before);
    } finally {
      unplace();
      query.dispose();
      from.dispose();
      to.dispose();
    }
  }

  /// 配下の効果 (D-715 → D-728 → D-738): オブジェクトのノード → 効果のノード(上から順にかかる)→ いちばん下の「効果を追加」
  /// (検索 FOW)。ノードを押すとパラメーターを開く。ノードの右に オン / オフ・上下の入れ替え・「…」(複製・削除)。
  /// [skip] = 上に出した図形の中身(ノードにしない)。
  List<Widget> _effectsSection(BuildContext context, PlusEditProject p, PlusEditObject o, void Function(PlusEditObject) put, {PlusEditEffect? skip}) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final lang = Localizations.localeOf(context).languageCode;
    final nodes = [for (final e in o.effects) if (e != skip) e];
    void move(PlusEditEffect e, int by) {
      final list = [...o.effects];
      final i = list.indexWhere((x) => x.id == e.id);
      var j = i + by;
      // 上に出した図形の中身は飛ばす。
      if (j >= 0 && j < list.length && list[j] == skip) j += by;
      if (i < 0 || j < 0 || j >= list.length) return;
      final other = list[j];
      list[i] = other;
      list[j] = e;
      put(o.copyWith(effects: list));
    }

    Future<void> more(BuildContext buttonContext, PlusEditEffect e) async {
      final box = buttonContext.findRenderObject();
      if (box is! RenderBox || !box.attached) return;
      final manager = ProviderScope.containerOf(this.context, listen: false).read(overlayManagerProvider);
      final pick = await manager.showDropdown<String>(id: 'exedit.effect.menu', ownerId: 'exedit.object', anchor: box.localToGlobal(Offset.zero) & box.size, dense: true, items: [
        RasqDropdownItem(l.plusEditDuplicate, 'duplicate'),
        RasqDropdownItem(l.plusEditRemove, 'delete', destructive: true),
      ]);
      final cur = _p?.byId(o.id);
      if (pick == null || cur == null) return;
      final i = cur.effects.indexWhere((x) => x.id == e.id);
      if (i < 0) return;
      if (pick == 'delete') put(cur.copyWith(effects: [for (final x in cur.effects) if (x.id != e.id) x]));
      if (pick == 'duplicate') put(cur.copyWith(effects: [...cur.effects]..insert(i + 1, PlusEditEffect(id: _newId(), spec: e.spec, enabled: e.enabled, params: e.params))));
    }

    return [
      const Divider(),
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [
          Text(l.plusEditEffects, style: RasqTypography.bodySmall.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(width: 8),
          Expanded(child: Text(l.plusEditEffectsOrder, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant), maxLines: 1, overflow: TextOverflow.ellipsis)),
        ]),
      ),
      // いちばん上: このオブジェクト(出力だけのノード)。
      _PlusEditNode(
        key: const ValueKey('exedit.node.source'),
        icon: switch (o.kind) { PlusEditKind.shape => Icons.pie_chart_outline, PlusEditKind.group => Icons.layers_outlined, PlusEditKind.image => Icons.image_outlined, PlusEditKind.paint => Icons.brush_outlined, PlusEditKind.text => Icons.text_fields, _ => Icons.movie_outlined },
        title: o.name.isEmpty ? o.kind.name : o.name,
        subtitle: o.kind == PlusEditKind.group ? l.plusEditGroupLayers : null,
      ),
      for (final e in nodes) ...[
        const _PlusEditWire(),
        () {
          final sp = _specOf(e.spec);
          final i = nodes.indexOf(e);
          final open = _openEffect == e.id;
          return _PlusEditNode(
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
              _NodeAction(key: ValueKey('exedit.effect.up.${e.id}'), icon: Icons.arrow_upward, tooltip: l.plusEditMoveUp, onPressed: i > 0 ? () => move(e, -1) : null),
              _NodeAction(key: ValueKey('exedit.effect.down.${e.id}'), icon: Icons.arrow_downward, tooltip: l.plusEditMoveDown, onPressed: i < nodes.length - 1 ? () => move(e, 1) : null),
              Builder(builder: (bctx) => _NodeAction(key: ValueKey('exedit.effect.more.${e.id}'), icon: Icons.more_horiz, tooltip: l.plusEditMore, onPressed: () => more(bctx, e))),
            ],
            body: open && (sp?.params.isNotEmpty ?? false) ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _paramRows(context, o, e)) : null,
          );
        }(),
      ],
      const _PlusEditWire(dashed: true),
      // いちばん下: 「効果を追加」→ 効果の検索 FOW。
      Center(
        child: OutlinedButton.icon(
          key: const ValueKey('exedit.addEffect'),
          icon: const Icon(Icons.add, size: 18),
          label: Text(l.plusEditAddEffect),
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
class _PlusEditNode extends StatelessWidget {
  const _PlusEditNode({super.key, required this.icon, required this.title, this.subtitle, this.actions = const [], this.body, this.onTap, this.selected = false, this.dim = false});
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
class _PlusEditWire extends StatelessWidget {
  const _PlusEditWire({this.dashed = false});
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

/// 道具のボタン 1 つ(アイコン + 名前、[active] ならハイライト)。[onTap] はボタンの場所(メニューを出す)を受け取る。
class _Tool {
  const _Tool(this.key, this.icon, this.label, {required this.onTap, this.active = false});
  final String key;
  final IconData icon;
  final String label;
  final bool active;
  final void Function(BuildContext buttonContext) onTap;
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({required this.tool, required this.accent});
  final _Tool tool;
  final Color accent;
  @override
  Widget build(BuildContext context) {
    final color = tool.active ? accent : Colors.white;
    return Builder(
      builder: (bctx) => InkWell(
        key: ValueKey(tool.key),
        borderRadius: BorderRadius.circular(8),
        onTap: () => tool.onTap(bctx),
        child: Container(
          constraints: const BoxConstraints(minWidth: 56),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          decoration: tool.active ? BoxDecoration(color: accent.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(8)) : null,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(tool.icon, color: color, size: 20),
            const SizedBox(height: 2),
            Text(tool.label, style: TextStyle(color: color, fontSize: 10), maxLines: 1),
          ]),
        ),
      ),
    );
  }
}

/// 帯の制御点の印(縦の線 + 上のひし形)。
class _PointMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2;
    final paint = Paint()..color = Colors.white;
    canvas.drawLine(Offset(x, 6), Offset(x, size.height), paint..strokeWidth = 1.5);
    canvas.drawPath(Path()..moveTo(x, 0)..lineTo(x + 4, 4)..lineTo(x, 8)..lineTo(x - 4, 4)..close(), paint);
  }

  @override
  bool shouldRepaint(_PointMarkPainter old) => false;
}

/// 値のボタン(点 + 「始まり→終わり」、D-738): 変化させるなら橙の点、させないなら灰の点。
class _ValueButton extends StatelessWidget {
  const _ValueButton({super.key, required this.animated, required this.text, required this.onPressed});
  final bool animated;
  final String text;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        minimumSize: const Size(0, 32),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        side: BorderSide(color: scheme.onSurface, width: 1.5),
      ),
      onPressed: onPressed,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: animated ? const Color(0xFFFFA000) : scheme.outline, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(text, style: RasqTypography.caption.copyWith(color: scheme.onSurface, fontWeight: FontWeight.w600, fontFeatures: const [FontFeature.tabularFigures()])),
      ]),
    );
  }
}

/// トランジションの見本(0〜1 の進み → 値の線)。[curve] が null なら横一直線(変化なし)。
class _CurvePainter extends CustomPainter {
  _CurvePainter(this.curve, this.tables, this.color);
  final String? curve;
  final Map<String, List<double>> tables;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    const pad = 8.0;
    final w = size.width - pad * 2, h = size.height - pad * 2;
    final path = Path();
    for (var k = 0; k <= 24; k++) {
      final t = k / 24;
      final v = curve == null ? 0.5 : plusEditCurve(curve!, t, tables: tables);
      final pt = Offset(pad + w * t, pad + h * (1 - v));
      k == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
    }
    canvas.drawPath(path, Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(_CurvePainter old) => old.curve != curve || old.color != color;
}

/// 2 カラムのときの FOW のカラム (D-755): 既定は右(最後のカラム)。右に置いたパネル([fowWidth] まで、カラムの中央)が [avoid] に
/// 被るなら、被りの面積が小さいカラムにする(同じなら右)。[fowTop] = パネルの上辺(画面の座標)。
int plusEditFowColumn({required List<FowColumnSlot> slots, required double fowWidth, required double fowTop, required Rect avoid}) {
  if (slots.length < 2) return 0;
  double overlap(FowColumnSlot c) {
    final w = math.min(fowWidth, c.width);
    final panel = Rect.fromLTRB(c.x + (c.width - w) / 2, fowTop, c.x + (c.width + w) / 2, double.maxFinite);
    final r = panel.intersect(avoid);
    return r.width > 0 && r.height > 0 ? r.width * r.height : 0;
  }

  final right = slots.length - 1;
  var best = right;
  var bestArea = overlap(slots[right]);
  if (bestArea == 0) return right;
  for (var i = right - 1; i >= 0; i--) {
    final a = overlap(slots[i]);
    if (a < bestArea) {
      best = i;
      bestArea = a;
    }
  }
  return best;
}
