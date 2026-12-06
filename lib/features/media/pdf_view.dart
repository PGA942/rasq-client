import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdfrx/pdfrx.dart' as pdfrx;
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';

import '../../backend/limited_http.dart';
import '../../l10n/l10n.dart';
import 'csv_view.dart' show FileViewerMessage;
import 'file_viewer_hooks.dart';

/// PDF の表示 (D-844): 全画面のビューワーで、PDF の添付を 1 ページずつ見せる。描くのは pdfrx(PDFium。iOS / Android /
/// macOS はネイティブ、Web は同梱の WASM)。
///
/// - ページ送りは**縦のスワイプ**(横はビューワーの前 / 次のメディア)と、右下の ↑ / ↓ のボタン、キーボードの ↑ / ↓ /
///   PageUp / PageDown。最初のページで下へ(最後のページで上へ)引くと、ビューワーの「引っ張って閉じる」へ渡す。
/// - 拡大は画像と同じ: ピンチ(1〜5 倍)とダブルタップ(2 倍 ⇔ 等倍、0.3 秒)。拡大中はページ送りとビューワーの
///   ページ送り / 引っ張って閉じるを止めてパンに譲る。ほかのメディアへ移ると等倍に戻す。
/// - 読むのは [pdfMaxBytes] まで。パスワード付きの PDF は開かない(案内だけ)。

/// 読む上限(バイト)。
const pdfMaxBytes = 64 * 1024 * 1024;
const pdfTimeout = Duration(minutes: 2);

/// 開いた PDF(ページ数と、1 ページを描く部品)。テストは作り物を渡す。
abstract interface class PdfPages {
  int get count;

  /// [index] は 0 から。
  Widget page(BuildContext context, int index);
  Future<void> dispose();
}

/// 読み込み + 開く(テストは差し替える)。
typedef PdfLoader = Future<PdfPages> Function(MediaItem item, {bool Function()? cancelled});

class _PdfrxPages implements PdfPages {
  _PdfrxPages(this.doc);
  final pdfrx.PdfDocument doc;
  @override
  int get count => doc.pages.length;
  @override
  Widget page(BuildContext context, int index) => pdfrx.PdfPageView(key: ValueKey('pdf.page.$index'), document: doc, pageNumber: index + 1, backgroundColor: Colors.white);
  @override
  Future<void> dispose() => doc.dispose();
}

/// パスワード付き(開かない)。
class PdfPasswordException implements Exception {
  const PdfPasswordException();
}

bool _initialized = false;

/// 添付の PDF を読んで開く。
Future<PdfPages> loadPdfPages(MediaItem item, {bool Function()? cancelled}) async {
  final res = await getLimited(item.url, maxBytes: pdfMaxBytes, timeout: pdfTimeout, cancelled: cancelled);
  if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
  if (!_initialized) {
    await pdfrx.pdfrxFlutterInitialize();
    _initialized = true;
  }
  try {
    final doc = await pdfrx.PdfDocument.openData(res.bodyBytes, sourceName: 'rasq-media:${item.id}', passwordProvider: () => null);
    return _PdfrxPages(doc);
  } on pdfrx.PdfPasswordException {
    throw const PdfPasswordException();
  }
}

/// 全画面のビューワーの PDF の 1 枚 (D-844)。
class PdfFileView extends StatefulWidget {
  const PdfFileView({super.key, required this.item, this.loader = loadPdfPages, this.hooks, this.active = true});
  final MediaItem item;
  final PdfLoader loader;
  final ViewerEdgeHooks? hooks;

  /// ビューワーでいま見ている 1 枚か。外れたら等倍に戻す。
  final bool active;

  @override
  State<PdfFileView> createState() => _PdfFileViewState();
}

class _PdfFileViewState extends State<PdfFileView> with TickerProviderStateMixin {
  PdfPages? _pages;
  Object? _error;
  bool _disposed = false;
  final _ctrl = PageController();
  int _page = 0;
  final _zoom = <int, TransformationController>{};
  bool _zoomed = false;
  AnimationController? _zoomAnim;
  final _focus = FocusNode(debugLabel: 'pdf');

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _error = null;
      _pages = null;
    });
    try {
      final p = await widget.loader(widget.item, cancelled: () => _disposed);
      if (_disposed) {
        unawaited(p.dispose());
        return;
      }
      setState(() => _pages = p);
    } catch (e) {
      if (!_disposed) setState(() => _error = e);
    }
  }

  @override
  void didUpdateWidget(covariant PdfFileView old) {
    super.didUpdateWidget(old);
    if (old.active && !widget.active) {
      for (final z in _zoom.values) {
        z.value = Matrix4.identity();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _zoomAnim?.dispose();
    for (final z in _zoom.values) {
      z.dispose();
    }
    _ctrl.dispose();
    _focus.dispose();
    unawaited(_pages?.dispose());
    super.dispose();
  }

  TransformationController _zoomOf(int i) => _zoom.putIfAbsent(i, () {
        final c = TransformationController();
        c.addListener(() => _syncZoomed(i));
        return c;
      });

  void _syncZoomed(int i) {
    if (i != _page || !mounted) return;
    final z = _zoomOf(i).value.getMaxScaleOnAxis() > 1.01;
    if (z == _zoomed) return;
    setState(() => _zoomed = z);
    widget.hooks?.onZoomed(z);
  }

  void _animateZoom(TransformationController c, Matrix4 target) {
    _zoomAnim?.dispose();
    final tween = Matrix4Tween(begin: c.value.clone(), end: target);
    final a = _zoomAnim = AnimationController(vsync: this, duration: const Duration(milliseconds: 300));
    final curve = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
    a.addListener(() => c.value = tween.evaluate(curve));
    a.forward();
  }

  void _go(int delta) {
    final p = _pages;
    if (p == null || !_ctrl.hasClients) return;
    final to = (_page + delta).clamp(0, p.count - 1);
    if (to == _page) return;
    _ctrl.animateToPage(to, duration: const Duration(milliseconds: 220), curve: Curves.easeOutCubic);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.arrowDown || k == LogicalKeyboardKey.pageDown) {
      _go(1);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowUp || k == LogicalKeyboardKey.pageUp) {
      _go(-1);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final err = _error;
    if (err != null) {
      final password = err is PdfPasswordException;
      return FileViewerMessage(
        key: const ValueKey('pdf.error'),
        icon: Icons.picture_as_pdf_outlined,
        text: password ? l10n.mediaPdfPassword : l10n.mediaFileLoadFailed('$err'),
        onRetry: password ? null : _load,
      );
    }
    final pages = _pages;
    if (pages == null) return const Center(child: CircularProgressIndicator(key: ValueKey('pdf.loading')));
    final scheme = Theme.of(context).colorScheme;
    return Focus(
      focusNode: _focus,
      autofocus: widget.active,
      onKeyEvent: _onKey,
      child: Stack(key: const ValueKey('pdf.view'), children: [
        Positioned.fill(
          child: ViewerEdgeListener(
            hooks: widget.hooks,
            child: PageView.builder(
              key: const ValueKey('pdf.pages'),
              controller: _ctrl,
              scrollDirection: Axis.vertical,
              // 端で止める(越えたぶんは閉じるへ渡す)。拡大中はパンに譲る。
              physics: _zoomed ? const NeverScrollableScrollPhysics() : const PageScrollPhysics(parent: ClampingScrollPhysics()),
              itemCount: pages.count,
              onPageChanged: (i) {
                final was = _zoomed;
                _zoomOf(_page).value = Matrix4.identity();
                setState(() {
                  _page = i;
                  _zoomed = false;
                });
                if (was) widget.hooks?.onZoomed(false);
              },
              itemBuilder: (context, i) {
                Offset focus = Offset.zero;
                return GestureDetector(
                  onDoubleTapDown: (d) => focus = d.localPosition,
                  onDoubleTap: () {
                    final z = _zoomOf(i);
                    _animateZoom(z, z.value.getMaxScaleOnAxis() > 1.01 ? Matrix4.identity() : (Matrix4.translationValues(-focus.dx, -focus.dy, 0)..scaleByDouble(2, 2, 1, 1)));
                  },
                  child: InteractiveViewer(
                    transformationController: _zoomOf(i),
                    minScale: 1,
                    maxScale: 5,
                    child: Padding(padding: const EdgeInsets.all(RasqSpacing.sm), child: Center(child: pages.page(context, i))),
                  ),
                );
              },
            ),
          ),
        ),
        // ページの数と送りのボタン(右下)。
        Positioned(
          right: RasqSpacing.sm,
          bottom: RasqSpacing.sm,
          child: DecoratedBox(
            decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(20)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              RasqIconButton(key: const ValueKey('pdf.prev'), icon: Icons.keyboard_arrow_up, color: Colors.white, tooltip: l10n.mediaPdfPrev, onPressed: _page > 0 ? () => _go(-1) : null),
              Text('${_page + 1} / ${pages.count}', key: const ValueKey('pdf.count'), style: RasqTypography.caption.copyWith(color: Colors.white, fontFeatures: const [FontFeature.tabularFigures()])),
              RasqIconButton(key: const ValueKey('pdf.next'), icon: Icons.keyboard_arrow_down, color: Colors.white, tooltip: l10n.mediaPdfNext, onPressed: _page < pages.count - 1 ? () => _go(1) : null),
            ]),
          ),
        ),
        if (pages.count == 0) Center(child: Text(l10n.mediaFileEmpty, style: TextStyle(color: scheme.onSurface))),
      ]),
    );
  }
}
