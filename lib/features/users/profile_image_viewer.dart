
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import '../../l10n/l10n.dart';
import '../theme/icon_theme/icon_theme_reader.dart' show iconThemeProvider;

import '../home/plugin_actions.dart';
import '../media/viewer_plugin_overlay.dart';
import '../../shell/window_controls.dart';

/// プロフィールのアイコン / バナーの全画面表示 (D-177)。黒背景 + ピンチズーム、
/// タップでヘッダーの表示切り替え。投稿のビューワー(`MediaViewerScreen`)と違い本文や投稿のアクションは無いが、
/// 全画面表示プラグイン(`viewer.overlay`)は同じく重なり (D-178)、**全画面アクションバー**(プラグインのトグル)も
/// ヘッダーの右に出る (D-246。投稿が無いので SNS のアクションボタンは並ばない)。
class ProfileImageViewerScreen extends ConsumerStatefulWidget {
  const ProfileImageViewerScreen({super.key, required this.url, this.title});
  final Uri url;
  final String? title;

  @override
  ConsumerState<ProfileImageViewerScreen> createState() => _ProfileImageViewerScreenState();
}

class _ProfileImageViewerScreenState extends ConsumerState<ProfileImageViewerScreen> with SingleTickerProviderStateMixin {
  bool _chrome = true;
  final _viewportKey = GlobalKey();
  final _imageKey = GlobalKey();
  Rect? _previousBounds;
  bool _pinching = false;
  bool? _horizontalDrag;
  double _edgeTravel = 0;

  /// 端から外へ引いた見た目のずれ (D-973、ユーザー指定 2026-12-17「限界以上スワイプできるように、視覚的なフィードバックが欲しい」):
  /// 画像の端から先へ引くと、画像ごとゴムのように少しずつ付いてきて、背景が薄くなる。離して閉じる距離に届かなければ戻る。
  Offset _pull = Offset.zero;
  late final AnimationController _pullBack = AnimationController(vsync: this, duration: const Duration(milliseconds: 220));
  Offset _pullFrom = Offset.zero;

  /// 引いた距離 → 見た目のずれ(引くほど重くなる、最大 [_pullMax])。
  static const _pullMax = 220.0;
  static double _rubber(double x) => x.sign * _pullMax * (1 - 1 / (x.abs() * 0.55 / _pullMax + 1));

  /// 閉じる距離(端から外へ引いた距離、前からの値)。
  static const dismissTravel = 56.0;

  Rect? _imageBounds(RenderBox viewport) {
    final image = _imageKey.currentContext?.findRenderObject();
    if (image is! RenderBox || !image.hasSize || image.size.isEmpty) return null;
    return MatrixUtils.transformRect(image.getTransformTo(viewport), Offset.zero & image.size);
  }

  void _onInteractionStart(ScaleStartDetails details) {
    _pullBack.stop();
    _edgeTravel = 0;
    _horizontalDrag = null;
    _pinching = details.pointerCount != 1;
    final viewport = _viewportKey.currentContext?.findRenderObject();
    _previousBounds = viewport is RenderBox ? _imageBounds(viewport) : null;
  }

  void _onInteractionUpdate(ScaleUpdateDetails details) {
    _pinching = _pinching || details.pointerCount != 1;
    if (_pinching) return;
    final viewport = _viewportKey.currentContext?.findRenderObject();
    if (viewport is! RenderBox || !viewport.hasSize) return;
    final bounds = _previousBounds;
    _previousBounds = _imageBounds(viewport);
    final delta = details.focalPointDelta;
    if (bounds == null || delta == Offset.zero) return;

    final horizontal = _horizontalDrag ??= delta.dx.abs() > delta.dy.abs();
    final distance = horizontal ? delta.dx : delta.dy;
    final leading = horizontal ? bounds.left : bounds.top;
    final trailing = horizontal ? bounds.right : bounds.bottom;
    final extent = horizontal ? viewport.size.width : viewport.size.height;
    // Count motion only once the visible image has reached its edge.
    final outward = distance > 0 ? leading >= -2 : trailing <= extent + 2;
    if (!outward || distance.sign != _edgeTravel.sign) _edgeTravel = 0;
    if (outward) _edgeTravel += distance;
    final pull = _rubber(_edgeTravel);
    final next = horizontal ? Offset(pull, 0) : Offset(0, pull);
    if (next != _pull) setState(() => _pull = next);
  }

  void _releasePull() {
    if (_pull == Offset.zero) return;
    _pullFrom = _pull;
    _pullBack.forward(from: 0);
  }

  void _onInteractionEnd(ScaleEndDetails details) {
    if (_pinching || _edgeTravel.abs() < dismissTravel || ModalRoute.of(context)?.isCurrent != true) {
      _releasePull();
      return;
    }
    Navigator.of(context).maybePop();
  }

  late final ViewerPluginOverlays _overlays = ViewerPluginOverlays(ref, onChanged: () {
    if (mounted) setState(() {});
  });

  @override
  void initState() {
    super.initState();
    _pullBack.addListener(() => setState(() => _pull = Offset.lerp(_pullFrom, Offset.zero, Curves.easeOutCubic.transform(_pullBack.value))!));
    WidgetsBinding.instance.addPostFrameCallback((_) => _overlays.ask(0, widget.url));
  }

  @override
  void dispose() {
    _overlays.dispose();
    _pullBack.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // アイコンの全画面表示にはテーマを付けない (D-587。テーマはその人のユーザーページとスレッドのページに出す)。
    const fg = Colors.white;
    final Widget image = Image.network(webHtmlElementStrategy: rasqWebImageStrategy, widget.url.toString(), fit: BoxFit.contain, errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined, color: fg, size: 48));
    // テーマを埋め込んだアイコンは、角の画素(テーマの符号)を隠す (2026-11-19 ユーザー指定): 基本の領域だけなら角丸、
    // 拡張の領域も使っていて「円」の指定なら円。テーマの無い画像(ヘッダーなど)はそのまま。
    final spec = ref.watch(iconThemeProvider(widget.url.toString())).value;
    final Widget picture = spec == null
        ? image
        : AspectRatio(
              key: ValueKey('imageViewer.iconMask.${spec.ext != null && !(spec.basic.hints?.roundedFrame ?? false) ? 'circle' : 'rounded'}'),
              aspectRatio: 1,
              child: spec.ext != null && !(spec.basic.hints?.roundedFrame ?? false)
                  ? ClipOval(child: image)
                  : LayoutBuilder(builder: (_, c) => ClipRRect(borderRadius: BorderRadius.circular(c.maxWidth * 0.2), child: image)),
          );
    final content = Stack(children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _chrome = !_chrome),
          // 端から外へ引いたぶん、画像ごとずらして少し縮める (D-973)。
          child: Transform.translate(
            key: const ValueKey('imageViewer.pull'),
            offset: _pull,
            child: Transform.scale(
              scale: 1 - (_pull.distance / _pullMax) * 0.08,
              child: InteractiveViewer(
            key: _viewportKey,
            onInteractionStart: _onInteractionStart,
            onInteractionUpdate: _onInteractionUpdate,
            onInteractionEnd: _onInteractionEnd,
            minScale: 1,
            maxScale: 5,
            child: Center(
              child: _overlays.wrap(0, KeyedSubtree(key: _imageKey, child: picture)),
            ),
              ),
            ),
          ),
        ),
        if (_chrome)
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(RasqSpacing.sm),
              child: Row(children: [
                AvoidWindowControls(
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.4), shape: BoxShape.circle),
                    child: RasqIconButton(icon: Icons.arrow_back_ios_new, size: 18, color: Colors.white, onPressed: () => Navigator.of(context).maybePop(), tooltip: context.l10n.usersImageViewerBack),
                  ),
                ),
                const SizedBox(width: RasqSpacing.sm),
                Expanded(child: Text(widget.title ?? '', style: RasqTypography.title.copyWith(color: fg), overflow: TextOverflow.ellipsis)),
                // 全画面アクションバー (D-246): 全画面表示プラグインのトグル。狭ければ横スクロール(右寄せ)。
                Flexible(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    reverse: true,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      for (final a in ref.watch(viewerPluginActionsProvider)) ...[
                        const SizedBox(width: 2),
                        if (ref.watch(viewerOverlayPluginsProvider).any((p) => p.id == a.plugin.id)) // switch を切ったものは出さない (契約 v0.14)
                          ViewerPluginToggle(
                            pluginId: a.plugin.id,
                            label: a.decl.label,
                            iconName: a.decl.icon,
                            // ON / OFF はこの全画面限り(契約 v0.14 temp)。長押しで「次からも自動でオン / オフ」。
                            enabled: _overlays.isOn(a.plugin.id),
                            status: _overlays.statusOf(0, a.plugin.id),
                            onPressed: () => _overlays.toggle(a.plugin.id, 0, widget.url),
                            onLongPress: (anchor) => showActionTempMenu(ref, anchor: anchor, action: a),
                          ),
                      ],
                    ]),
                  ),
                ),
              ]),
            ),
          ),
      ]);
    // 引くほど背景を薄く(黒の濃さだけ)(D-973)。
    return Scaffold(backgroundColor: Colors.black.withValues(alpha: 1 - (_pull.distance / _pullMax) * 0.45), body: content);
  }
}
