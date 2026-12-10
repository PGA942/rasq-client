import 'dart:io';
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rrl_core/rrl_core.dart';
import 'package:rrl_renderer/rrl_renderer.dart';

import '../../app/providers.dart';
import '../../l10n/l10n.dart';
import 'slot_plugins.dart';

/// プラグインの編集パネル (D-249、契約 v0.10 §2.2): 加工画面([ProMediaEditorScreen])の**上に重ねて**出す、
/// プラグイン 1 つぶんの編集セッション。以前の専用画面(MediaEditorScreen、D-169〜D-172)を加工画面に統合したもの。
///
/// - 入口は加工画面の下段バーのボタン(マニフェストの `actions` の `slot: "composer.media"`。並べ替え / バンドルは
///   アクションバーの編集と同じ仕組み)。プラグイン / ジャンルの切り替え列はもう無い(バーとバンドルがその役)。
/// - 中央にプレビュー(`composer.media.preview` でほぼリアルタイムに差し替わる)+ 重ね(`composer.media.overlay`)。
/// - 下に横方向リスト = このプラグインの全編集ボタン(`media.edit` の `genres`)。パラメーターはプラグインの下付き FOW。
/// - 押されたボタンの宣言 id が `genres` のアクション id と同じなら、開いた直後にその `media.action` を呼ぶ。
/// - ヘッダーに キャンセル / 適用。結果は [onDone] へ(null = キャンセル)。
class MediaEditResult {
  const MediaEditResult({required this.bytes, required this.mimeType, this.name})
      : job = null,
        overlay = null,
        backToEditor = false;

  /// 通常の編集に戻す (D-770、PlusEdit の「通常の編集に戻る」): [bytes] の動画を通常の編集で開き直し、[overlay](透明なコマ)を
  /// その上に重ねる。
  const MediaEditResult.backToEditor({required this.bytes, required this.mimeType, this.name, this.overlay})
      : job = null,
        backToEditor = true;

  /// あとで書き出す (D-742、ユーザー指定 2026-11-27「動画の変換 / 書き出し中にコンポーザーを stick にして、ほかの画面を見られるように」):
  /// 編集の画面はすぐ閉じ、呼んだ側(コンポーザー)が [job] を裏で走らせて中身を受け取る。[bytes] は空。
  MediaEditResult.deferred({required MediaExportJob this.job, required this.mimeType, this.name})
      : bytes = Uint8List(0),
        overlay = null,
        backToEditor = false;

  final Uint8List bytes;
  final String mimeType;
  final String? name;
  final MediaExportJob? job;
  final MediaEditorOverlay? overlay;
  final bool backToEditor;

  bool get isDeferred => job != null;
}

/// 動画の上に重ねる透明なコマ (D-770): [dir] に `f<番号 6 桁>.png`(番号 = 動画の時刻 × [fps]、無いコマは何も重ねない)。
/// 絵は動画と同じ縦横比で、動画いっぱいに重ねる。
@immutable
class MediaEditorOverlay {
  const MediaEditorOverlay({required this.dir, required this.fps});
  final String dir;
  final double fps;

  /// 動画の時刻 [at] のコマのファイル(無ければ null)。
  String? frameAt(Duration at) {
    if (at < Duration.zero) return null;
    final f = '$dir/f${(at.inMicroseconds * fps / 1000000).floor().toString().padLeft(6, '0')}.png';
    return File(f).existsSync() ? f : null;
  }
}

/// 裏で走らせる書き出し: 進み具合(0〜1、分からなければ null)を知らせながら、できた中身を返す。[cancel] で止められる (D-747)。
typedef MediaExportJob = Future<MediaEditResult> Function(void Function(double? progress) onProgress, MediaExportCancel cancel);

/// 裏の書き出しを止める口 (D-747、コンポーザーの「キャンセル」): 書き出しの側が [onCancel] で止め方を登録し、コンポーザーが [cancel]。
class MediaExportCancel {
  bool _cancelled = false;
  final _handlers = <void Function()>[];

  bool get cancelled => _cancelled;

  /// 止めるときにすること(もう止めていれば、すぐ)。
  void onCancel(void Function() f) {
    if (_cancelled) {
      f();
    } else {
      _handlers.add(f);
    }
  }

  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    for (final h in _handlers) {
      try {
        h();
      } catch (_) {}
    }
    _handlers.clear();
  }
}

/// 止めたので書き出さなかった (D-747)。
class MediaExportCancelled implements Exception {
  const MediaExportCancelled();
  @override
  String toString() => 'export cancelled';
}

const mediaEditorPreviewKey = Key('media.editor.preview');
const mediaEditorStripKey = Key('media.editor.strip');
const mediaEditorOverlayKey = Key('media.editor.overlay');

class MediaPluginPanel extends ConsumerStatefulWidget {
  const MediaPluginPanel({super.key, required this.plugin, required this.bytes, required this.name, required this.mimeType, this.actionId, required this.onDone});
  final SlotPlugin plugin;
  final Uint8List bytes;
  final String name;
  final String mimeType;

  /// 押されたボタンの宣言 id(`media.edit` に `actionId` で渡る)。
  final String? actionId;
  final void Function(MediaEditResult? result) onDone;
  @override
  ConsumerState<MediaPluginPanel> createState() => _MediaPluginPanelState();
}

/// 下付きリストの 1 ボタン = (プラグイン, ジャンル, アクション)。
typedef _Entry = ({MediaGenre genre, MediaAction action});

class _MediaPluginPanelState extends ConsumerState<MediaPluginPanel> {
  SlotPlugin get _plugin => widget.plugin;
  MediaEditSession? _session;
  late Uint8List _preview = widget.bytes;
  late String _previewMime = widget.mimeType;

  /// プレビューの画素数(重ねの座標系)。`composer.media.preview` の width/height、無ければ復号して測る。
  (int, int)? _previewSize;
  Uint8List? _measuring;

  /// プレビューの上に重ねる RRL(`composer.media.overlay`、契約 v0.5)。
  RrlNode? _overlayRoot;

  /// 合わせる先 (契約 v0.6、D-174): 重ねの Box の key。ダブルタップ → 「この上にドラッグ」で入る。
  final Set<String> _snapKeys = {};

  /// 下付き横リスト: 中身が変わったら初期位置を中央に(D-172)。
  ScrollController? _strip;
  String _stripKey = '';

  bool _closing = false;
  String? _note;
  late final SlotPluginsNotifier _slots = ref.read(slotPluginsProvider.notifier);
  late final OverlayManager _overlay = ref.read(overlayManagerProvider);
  final List<(ValueNotifier<double>, VoidCallback)> _fowHeightListeners = [];

  @override
  void initState() {
    super.initState();
    _slots.openFows.addListener(_onFows);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // 下の FOW(コンポーザー等)は退避、自分の下付き FOW(プラグイン)だけ出す (D-169)。
      _suspendOthers();
      _open();
    });
  }

  void _onFows() {
    if (!mounted) return;
    // 下付き FOW の高さに追従してプレビューを縮める。
    for (final (n, l) in _fowHeightListeners) {
      n.removeListener(l);
    }
    _fowHeightListeners.clear();
    for (final e in _overlay.entries) {
      final fow = e.fow;
      if (fow == null || !e.id.startsWith('fow.slot.${_plugin.id}.')) continue;
      void l() {
        if (mounted) setState(() {});
      }
      fow.heightFactor.addListener(l);
      _fowHeightListeners.add((fow.heightFactor, l));
    }
    setState(() {});
  }

  /// 自分(いま編集に使っているプラグイン)の下付き FOW だけ出し、他は退避。
  // 同じ受け手のメソッドの切り取りは等しい(releaseFowSuspend で自分のものか見分ける、D-743)。
  bool _suspendFilter(RasqOverlayEntry e) => !e.id.startsWith('fow.slot.${_plugin.id}.') && !e.id.startsWith('fow.media.');
  void _suspendOthers() => _overlay.setFowSuspend(_suspendFilter);

  /// 開いている下付き FOW が画面下端から占める高さ(px)。無ければ 0。
  /// パネルの実測(前フレームの位置)を優先し、まだ描かれていなければ heightFactor から見積もる。
  double _fowInset(Size size) {
    var inset = 0.0;
    for (final e in _overlay.entries) {
      final fow = e.fow;
      if (fow == null || !e.id.startsWith('fow.slot.${_plugin.id}.')) continue;
      final box = fow.previewBoundaryKey.currentContext?.findRenderObject() as RenderBox?;
      if (box != null && box.hasSize && box.attached) {
        inset = math.max(inset, size.height - box.localToGlobal(Offset.zero).dy);
      } else {
        inset = math.max(inset, size.height * fow.heightFactor.value);
      }
    }
    return inset.clamp(0, size.height * 0.8);
  }

  double _lastInset = 0;

  Future<void> _open() async {
    final plugin = _plugin;
    final s = await _slots.mediaEditorOpen(
      plugin,
      name: widget.name,
      mimeType: widget.mimeType,
      bytes: widget.bytes,
      actionId: widget.actionId,
      onPreview: (bytes, mime, w, h) {
        if (!mounted) return;
        setState(() {
          _preview = bytes;
          _previewMime = mime;
          _previewSize = (w != null && h != null && w > 0 && h > 0) ? (w, h) : null;
        });
      },
      onOverlay: (root) {
        if (mounted) setState(() => _overlayRoot = root);
      },
      // 旧形(プラグイン自身の FOW → replace)や即差し替え形: そのまま結果にする。
      onReplace: (bytes, mime, name) => _finish(MediaEditResult(bytes: bytes, mimeType: mime, name: name)),
    );
    if (!mounted || _closing) {
      // 開いている途中で × / 戻る: 返ってきたセッションは閉じておく(プラグイン側に残さない)。
      if (s != null) unawaited(_slots.mediaCancel(s));
      return;
    }
    setState(() {
      _overlayRoot = null;
      _snapKeys.clear();
      _session = s;
      _note = s == null && !_closing ? appL10n.pluginsMediaPanelNotEditable(plugin.manifest.name) : null;
    });
    _suspendOthers();
    _onFows();
    // 押されたボタンがそのまま編集の 1 つなら、すぐ始める(契約 v0.10)。
    final want = widget.actionId;
    if (s != null && want != null) {
      for (final g in s.genres) {
        for (final a in g.actions) {
          if (a.id == want) {
            await _slots.mediaAction(s, g.id, a.id);
            return;
          }
        }
      }
    }
  }

  /// 幅 / 高さが来なかったプレビューを復号して測る(重ねがあるときだけ)。
  void _measurePreview() {
    if (_previewSize != null || identical(_measuring, _preview) || _overlayRoot == null) return;
    final bytes = _preview;
    _measuring = bytes;
    // SVG は viewBox の大きさ (D-472)。
    if (_previewMime.toLowerCase() == 'image/svg+xml') {
      final vb = SvgLite.parse(utf8.decode(bytes, allowMalformed: true))?.viewBox;
      if (vb != null && vb.width >= 1 && vb.height >= 1) setState(() => _previewSize = (vb.width.round(), vb.height.round()));
      return;
    }
    ui.decodeImageFromList(bytes, (img) {
      if (!mounted || !identical(bytes, _preview)) return;
      setState(() => _previewSize = (img.width, img.height));
      img.dispose();
    });
  }

  /// プレビューの絵。SVG(加工画面の SVG モード、D-472)は許可リストで消毒して描く(白い紙の上に)。読めなければ null。
  Widget? _image(BoxFit fit) {
    if (_previewMime.toLowerCase() == 'image/svg+xml') {
      final doc = SvgLite.parse(utf8.decode(_preview, allowMalformed: true));
      return doc == null ? null : ColoredBox(color: Colors.white, child: SvgLiteView(doc: doc, fit: fit));
    }
    return Image.memory(_preview, fit: fit, gaplessPlayback: true, errorBuilder: (_, _, _) => fit == BoxFit.fill ? const SizedBox.shrink() : const Icon(Icons.broken_image_outlined, color: Colors.white, size: 48));
  }

  /// プレビュー(+ 重ね)。重ねはプレビューの画素数の Stack を表示倍率に合わせて拡縮する(ビューワーの重ねと同じ作法)。
  Widget _previewWidget() {
    // 画像でない添付(動画 / 音声)は、プラグインがプレビューを出すまで印だけ。
    if (!_previewMime.startsWith('image/')) return Icon(_previewMime.startsWith('audio/') ? Icons.graphic_eq : Icons.movie_outlined, color: Colors.white54, size: 64);
    final image = _image(BoxFit.contain) ?? const Icon(Icons.broken_image_outlined, color: Colors.white, size: 48);
    final root = _overlayRoot;
    final size = _previewSize;
    if (root == null) return image;
    if (size == null) {
      _measurePreview();
      return image;
    }
    final controller = _plugin.runtime.view;
    final boxes = _overlayBoxes(root);
    final targets = [for (final b in boxes) if (_snapKeys.contains(b.key)) b];
    return FittedBox(
      fit: BoxFit.contain,
      child: SizedBox(
        key: mediaEditorOverlayKey,
        width: size.$1.toDouble(),
        height: size.$2.toDouble(),
        child: Stack(fit: StackFit.expand, children: [
          _image(BoxFit.fill) ?? const SizedBox.shrink(),
          // ダブルタップ (v0.6): 合わせる先の指定。子の tap / drag はそのまま(ダブルタップ判定ぶんだけ tap が遅れる)。
          GestureDetector(
            behavior: HitTestBehavior.translucent,
            onDoubleTapDown: (d) => _onOverlayDoubleTap(boxes, d.localPosition, d.globalPosition),
            child: RrlRenderer(
              node: root,
              host: RrlHost(
                instanceScope: controller.document?.scope ?? _plugin.id,
                scope: RrlScope({}),
                geometry: controller.geometry,
                mediaPolicy: _plugin.mediaPolicy,
                onEvent: (nodeId, kind, {fn, payload = const {}}) => controller.handleEvent(nodeId, kind, fn: fn, payload: _withSnap(boxes, nodeId, kind, payload)),
              ),
            ),
          ),
          // 合わせる先の強調(点線)。
          if (targets.isNotEmpty) IgnorePointer(child: CustomPaint(painter: _SnapPainter(targets))),
        ]),
      ),
    );
  }

  /// 重ねの `Box`(left/top/width/height 付き)を集める。
  static List<_OvBox> _overlayBoxes(RrlNode root) {
    final out = <_OvBox>[];
    for (final c in root.c) {
      if (c.t != 'Box') continue;
      final rect = overlayBoxRect(c.p['left'], c.p['top'], c.p['width'], c.p['height']);
      if (rect == null) continue;
      final angle = (c.p['angle'] as num?)?.toDouble() ?? 0;
      out.add(_OvBox(key: c.k ?? '#${out.length}', label: c.p['label'] as String?, rect: rect, angle: angle.isFinite ? angle % 360 : 0));
    }
    return out;
  }

  /// `drag` の `end` に `snap` を添える (契約 v0.6): 指を離した位置(ノード左上 + x,y)が合わせる先の中なら。
  Map<String, Object?> _withSnap(List<_OvBox> boxes, String nodeId, String kind, Map<String, Object?> payload) {
    if (kind != 'drag' || payload['phase'] != 'end' || _snapKeys.isEmpty) return payload;
    final key = nodeId.split(':').last;
    final self = boxes.where((b) => b.key == key).firstOrNull;
    final pt = Offset((self?.rect.left ?? 0) + ((payload['x'] as num?)?.toDouble() ?? 0), (self?.rect.top ?? 0) + ((payload['y'] as num?)?.toDouble() ?? 0));
    for (final t in boxes.reversed) {
      if (t.key == key || !_snapKeys.contains(t.key) || !t.contains(pt)) continue;
      return {...payload, 'snap': {'key': t.key, if (t.label != null) 'label': t.label, 'left': t.rect.left, 'top': t.rect.top, 'width': t.rect.width, 'height': t.rect.height, 'angle': t.angle}};
    }
    return payload;
  }

  Future<void> _onOverlayDoubleTap(List<_OvBox> boxes, Offset local, Offset global) async {
    final hit = boxes.reversed.where((b) => b.contains(local)).firstOrNull;
    final isTarget = hit != null && _snapKeys.contains(hit.key);
    final pick = await _overlay.showDropdown<String>(id: 'media.editor.snap', anchor: global & const Size(1, 1), dense: true, items: [
      if (hit != null) RasqDropdownItem(isTarget ? context.l10n.pluginsMediaSnapDragUnset : context.l10n.pluginsMediaSnapDragSet, 'toggle', checked: isTarget),
      RasqDropdownItem(context.l10n.pluginsMediaSnapPick, 'pick'),
      if (_snapKeys.isNotEmpty) RasqDropdownItem(context.l10n.pluginsMediaSnapClearAll, 'clear'),
    ]);
    if (pick == null || !mounted) return;
    switch (pick) {
      case 'toggle':
        final key = hit?.key;
        if (key != null) setState(() => isTarget ? _snapKeys.remove(key) : _snapKeys.add(key));
      case 'pick':
        _openSnapFow();
      case 'clear':
        setState(_snapKeys.clear);
    }
  }

  /// 合わせる先を選ぶ FOW: label 付きの Box を一覧、複数選択。
  void _openSnapFow() {
    _overlay.showFow<void>(
      id: 'fow.media.snap',
      spec: FowSpec(type: FowPanelType.widget, title: context.l10n.pluginsMediaSnapTitle, cancelText: context.l10n.pluginsMediaClose, initialHeightFactor: 0.45, dockAboveFooter: true),
      builder: (ctx, handle) => StatefulBuilder(builder: (ctx, setLocal) {
        final root = _overlayRoot;
        final boxes = root == null ? const <_OvBox>[] : _overlayBoxes(root).where((b) => b.label != null).toList();
        if (boxes.isEmpty) return Center(child: Text(ctx.l10n.pluginsMediaSnapEmpty, style: RasqTypography.bodySmall));
        return ListView(padding: EdgeInsets.zero, children: [
          for (final b in boxes)
            RasqListTile(
              key: ValueKey('media.snap.${b.key}'),
              title: b.label!,
              subtitle: b.angle == 0 ? ctx.l10n.pluginsMediaSnapSize(b.rect.width.round(), b.rect.height.round()) : ctx.l10n.pluginsMediaSnapSizeAngle(b.rect.width.round(), b.rect.height.round(), b.angle.round()),
              chevron: false,
              trailing: Icon(_snapKeys.contains(b.key) ? Icons.check_box : Icons.check_box_outline_blank, color: _snapKeys.contains(b.key) ? RasqColors.accent : null),
              onTap: () {
                setState(() => _snapKeys.contains(b.key) ? _snapKeys.remove(b.key) : _snapKeys.add(b.key));
                setLocal(() {});
              },
            ),
        ]);
      }),
    );
  }

  Future<void> _act(_Entry e) async {
    final s = _session;
    if (s == null) return;
    await _slots.mediaAction(s, e.genre.id, e.action.id);
  }

  void _finish(MediaEditResult? result) {
    if (_closing || !mounted) return;
    _closing = true;
    widget.onDone(result);
  }

  Future<void> _commit() async {
    final s = _session;
    if (s == null) {
      _finish(null);
      return;
    }
    final r = await _slots.mediaCommit(s);
    if (!mounted) return;
    if (r == null) {
      setState(() => _note = appL10n.pluginsMediaPanelNoResult);
      return;
    }
    _finish(MediaEditResult(bytes: r.$1, mimeType: r.$2, name: r.$3));
  }

  /// キャンセル(× / 戻る)。**プラグインの返事を待たずに閉じる**: プラグインは専用 isolate で 1 つずつ呼びを処理するので、
  /// 編集(`media.action` / プレビューの作り直し)の最中に `media.cancel` の返事を待つと、終わるまで × が効かなかった
  /// (ユーザー報告 2026-11-16)。`media.cancel` は後ろで送り、プラグインの下付き FOW もすぐ閉じる([SlotPluginsNotifier.mediaCancel])。
  void _cancel() {
    if (_closing) return;
    final s = _session;
    _finish(null);
    if (s != null) unawaited(_slots.mediaCancel(s));
  }

  @override
  void dispose() {
    _overlay.releaseFowSuspend(_suspendFilter);
    _slots.openFows.removeListener(_onFows);
    for (final (n, l) in _fowHeightListeners) {
      n.removeListener(l);
    }
    _strip?.dispose();
    final s = _session;
    if (s != null && !_closing) _slots.mediaCancel(s);
    super.dispose();
  }

  /// 下付きリストの中身 = このプラグインの全編集ボタン。
  List<_Entry> get _entries => [for (final g in _session?.genres ?? const <MediaGenre>[]) for (final a in g.actions) (genre: g, action: a)];

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final fowH = _fowInset(size);
    // パネルの実測は 1 フレーム遅れるので、変わっていたら次のフレームで追従する。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final now = _fowInset(MediaQuery.sizeOf(context));
      if ((now - _lastInset).abs() > 0.5) setState(() => _lastInset = now);
    });
    _lastInset = fowH;
    final entries = _entries;
    final subtitle = _plugin.manifest.name;
    // 加工画面の上に重ねる(ルートではない)。戻る操作はキャンセル。
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _cancel();
      },
      child: Material(
      color: Colors.black,
      child: Stack(children: [
        Column(children: [
          // ヘッダー: キャンセル / タイトル / 適用。
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.all(RasqSpacing.sm),
              child: Row(children: [
                _Circle(child: RasqIconButton(icon: Icons.close, size: 18, color: Colors.white, tooltip: context.l10n.pluginsMediaCancel, onPressed: _cancel)),
                const Spacer(),
                Text(subtitle, style: RasqTypography.bodySmall.copyWith(color: Colors.white70), overflow: TextOverflow.ellipsis),
                const Spacer(),
                FilledButton(key: const ValueKey('media.editor.apply'), onPressed: _commit, child: Text(context.l10n.pluginsMediaApply)),
              ]),
            ),
          ),
          // 中央のプレビュー(画面の 70%。残りの高さに収まる範囲で)。
          Expanded(
            child: LayoutBuilder(
              builder: (ctx, c) => Center(
                child: AnimatedContainer(
                  key: mediaEditorPreviewKey,
                  duration: const Duration(milliseconds: 180),
                  width: math.max(48, math.min(size.width * 0.7, c.maxWidth - 16)),
                  height: math.max(48, math.min(size.height * 0.7, c.maxHeight - 8)),
                  alignment: Alignment.center,
                  child: _previewWidget(),
                ),
              ),
            ),
          ),
          // 第 2 階層 = 下付きの横方向リスト(端はフェードアウト)。
          SizedBox(
            key: mediaEditorStripKey,
            height: 84,
            child: entries.isEmpty
                ? Center(child: Text(_session == null ? '' : context.l10n.pluginsMediaPanelNoEdits, style: RasqTypography.caption.copyWith(color: Colors.white54)))
                : LayoutBuilder(builder: (ctx, c) {
                    // 初期はセンター揃え (D-172): 収まるなら中央に並べ、はみ出すなら中央から始める。
                    const itemW = 68.0;
                    const gap = RasqSpacing.sm;
                    const pad = 24.0;
                    final content = pad * 2 + entries.length * itemW + (entries.length - 1) * gap;
                    final key = '${_plugin.id}:${entries.length}';
                    if (key != _stripKey) {
                      _stripKey = key;
                      _strip?.dispose();
                      _strip = ScrollController(initialScrollOffset: math.max(0, (content - c.maxWidth) / 2));
                    }
                    return ShaderMask(
                      shaderCallback: (r) => const LinearGradient(colors: [Colors.transparent, Colors.black, Colors.black, Colors.transparent], stops: [0, 0.08, 0.92, 1]).createShader(r),
                      blendMode: BlendMode.dstIn,
                      child: ListView.separated(
                        controller: _strip,
                        scrollDirection: Axis.horizontal,
                        padding: EdgeInsets.symmetric(horizontal: content < c.maxWidth ? pad + (c.maxWidth - content) / 2 : pad, vertical: 6),
                        itemCount: entries.length,
                        separatorBuilder: (_, _) => const SizedBox(width: gap),
                        itemBuilder: (_, i) {
                          final e = entries[i];
                          return _StripAction(
                            key: ValueKey('media.action.${_plugin.id}.${e.genre.id}.${e.action.id}'),
                            icon: rrlIconFor(e.action.icon, Icons.tune),
                            label: e.action.label,
                            sub: e.genre.label,
                            onTap: () => _act(e),
                          );
                        },
                      ),
                    );
                  }),
          ),
          // 下付き FOW(プラグインのパラメーター)の分だけ空ける。
          AnimatedContainer(duration: const Duration(milliseconds: 180), height: fowH),
        ]),
        if (_note != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: 84 + fowH + 8,
            child: Center(child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(999)), child: Text(_note!, style: RasqTypography.caption.copyWith(color: Colors.white)))),
          ),
      ]),
      ),
    );
  }
}

/// 下付き横リストの 1 ボタン: 丸アイコン + 短いラベル(+ プラグイン名)。
class _StripAction extends StatelessWidget {
  const _StripAction({super.key, required this.icon, required this.label, this.sub, this.onTap});
  final IconData icon;
  final String label;
  final String? sub;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: 68,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Material(
              color: Colors.black.withValues(alpha: 0.45),
              shape: const CircleBorder(side: BorderSide(color: Colors.white70, width: 1.2)),
              child: SizedBox(width: 40, height: 40, child: Icon(icon, size: 20, color: Colors.white)),
            ),
            const SizedBox(height: 2),
            Text(label, style: RasqTypography.caption.copyWith(color: Colors.white, fontSize: 10), maxLines: 1, overflow: TextOverflow.ellipsis),
            if (sub != null) Text(sub!, style: RasqTypography.caption.copyWith(color: Colors.white54, fontSize: 9), maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
        ),
      );
}

class _Circle extends StatelessWidget {
  const _Circle({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => DecoratedBox(decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.45), shape: BoxShape.circle), child: child);
}

/// 重ねの Box の座標の上限(画素)。プラグインが渡す値なので、これより外は切り詰める (D-407、指摘 #24)。
const overlayBoxMaxExtent = 16384.0;

/// 重ねの Box の矩形 (D-407、指摘 #24): 数でない / 無限 / NaN / 負の大きさは捨て、座標は ±[overlayBoxMaxExtent] に切り詰める
/// (巨大な枠で、ホストの描画(点線)を長く占有させない)。
@visibleForTesting
Rect? overlayBoxRect(Object? left, Object? top, Object? width, Object? height) {
  if (left is! num || top is! num || width is! num || height is! num) return null;
  final v = [left.toDouble(), top.toDouble(), width.toDouble(), height.toDouble()];
  if (v.any((x) => !x.isFinite) || v[2] < 0 || v[3] < 0) return null;
  double c(double x) => x.clamp(-overlayBoxMaxExtent, overlayBoxMaxExtent);
  final l = c(v[0]), t = c(v[1]);
  return Rect.fromLTRB(l, t, c(l + v[2]), c(t + v[3]));
}

/// 1 辺あたりの点線の数の上限 (指摘 #24)。辺が長ければ、点線の間隔を広げる(仕事の量はプラグインの座標に依らない)。
const snapMaxDashesPerEdge = 256;

/// 合わせる先として点線を描く枠の数の上限 (指摘 #24)。
const snapMaxTargets = 32;

/// 点線 1 辺ぶんの線分。[bounds] があれば、その外(画面外)の部分は描かない。数は [snapMaxDashesPerEdge] まで。
@visibleForTesting
List<(Offset, Offset)> snapDashSegments(Offset a, Offset b, {double dash = 6, Rect? bounds}) {
  if (!a.isFinite || !b.isFinite) return const [];
  if (bounds != null) {
    // 軸に平行な辺(回転なし)は、見える範囲に切り詰める。
    if (a.dy == b.dy) {
      if (a.dy < bounds.top || a.dy > bounds.bottom) return const [];
      final lo = math.max(math.min(a.dx, b.dx), bounds.left), hi = math.min(math.max(a.dx, b.dx), bounds.right);
      if (lo > hi) return const [];
      (a, b) = (Offset(lo, a.dy), Offset(hi, a.dy));
    } else if (a.dx == b.dx) {
      if (a.dx < bounds.left || a.dx > bounds.right) return const [];
      final lo = math.max(math.min(a.dy, b.dy), bounds.top), hi = math.min(math.max(a.dy, b.dy), bounds.bottom);
      if (lo > hi) return const [];
      (a, b) = (Offset(a.dx, lo), Offset(a.dx, hi));
    }
  }
  final len = (b - a).distance;
  if (len == 0) return const [];
  // 点線の周期(線 + 隙間)。長い辺では広げて、数を上限までに抑える。
  final period = math.max(dash * 2, len / snapMaxDashesPerEdge);
  final on = period / 2;
  final out = <(Offset, Offset)>[];
  for (var d = 0.0; d < len && out.length < snapMaxDashesPerEdge; d += period) {
    final e = math.min(d + on, len);
    out.add((Offset.lerp(a, b, d / len)!, Offset.lerp(a, b, e / len)!));
  }
  return out;
}

/// 重ねの Box(合わせる先の候補 / ドラッグ対象)。
class _OvBox {
  const _OvBox({required this.key, this.label, required this.rect, this.angle = 0});
  final String key;
  final String? label;
  final Rect rect;

  /// 度(中心で回転)。
  final double angle;

  /// 回転を戻してから矩形に入っているか。
  bool contains(Offset p) {
    if (angle == 0) return rect.contains(p);
    final c = rect.center;
    final a = -angle * math.pi / 180;
    final d = p - c;
    final r = Offset(d.dx * math.cos(a) - d.dy * math.sin(a), d.dx * math.sin(a) + d.dy * math.cos(a)) + c;
    return rect.contains(r);
  }
}

/// 合わせる先の点線(回転つき)。
class _SnapPainter extends CustomPainter {
  const _SnapPainter(this.targets);
  final List<_OvBox> targets;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = RasqColors.accent;
    // 見える範囲(少し外まで)。回転なしの辺はここに切り詰める (指摘 #24)。
    final bounds = (Offset.zero & size).inflate(8);
    for (final t in targets.take(snapMaxTargets)) {
      canvas.save();
      if (t.angle != 0) {
        canvas.translate(t.rect.center.dx, t.rect.center.dy);
        canvas.rotate(t.angle * math.pi / 180);
        canvas.translate(-t.rect.center.dx, -t.rect.center.dy);
      }
      final r = t.rect.inflate(3);
      void seg(Offset a, Offset b) {
        for (final (p, q) in snapDashSegments(a, b, bounds: t.angle == 0 ? bounds : null)) {
          canvas.drawLine(p, q, paint);
        }
      }
      seg(r.topLeft, r.topRight);
      seg(r.topRight, r.bottomRight);
      seg(r.bottomRight, r.bottomLeft);
      seg(r.bottomLeft, r.topLeft);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_SnapPainter old) => old.targets != targets;
}
