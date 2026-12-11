import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:video_player/video_player.dart';

import '../../../app/navigation.dart';
import '../../../app/providers.dart';
import '../../../l10n/l10n.dart';
import '../../compose/poll_media/poll_media_io.dart' show watchPollMediaAssignment;
import '../../home/post_poll.dart' show sendPollVote;
import '../../post/open_link.dart' show openLinkFromPost;
import '../../profile/public_page_meta.dart' show publicPageMetaProvider;
import 'swing_osp_band.dart';
import 'swing_osp_io.dart';
import 'swing_osp_runtime.dart';
import 'swing_osp_scene.dart';

/// Swing OSP を全画面で再生する (D-894)。[band] は読んである帯(無ければ、開いてから動画のコマで読む)。
Future<void> openSwingOspPlayer(BuildContext context, Post post, {SwingOspBand? band}) =>
    Navigator.of(context, rootNavigator: true).push(PageRouteBuilder<void>(
      opaque: true,
      fullscreenDialog: true,
      pageBuilder: (_, _, _) => SwingOspPlayerScreen(post: post, band: band),
      transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
    ));

/// タイムラインの 1 枚目のタイルに重ねる「▶ Swing OSP」。帯が読めた投稿だけ出る。
class SwingOspBadge extends ConsumerWidget {
  const SwingOspBadge({super.key, required this.post});
  final Post post;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final band = watchSwingOspBand(ref, post);
    if (band == null) return const SizedBox.shrink();
    return Align(
      alignment: Alignment.topLeft,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Material(
          color: Colors.black.withValues(alpha: 0.6),
          shape: const StadiumBorder(),
          child: InkWell(
            key: ValueKey('swingOsp.badge.${post.key}'),
            customBorder: const StadiumBorder(),
            onTap: () => openSwingOspPlayer(context, post, band: band),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.play_arrow_rounded, size: 16, color: Colors.white),
                const SizedBox(width: 2),
                Text(context.l10n.swingOspBadge, style: RasqTypography.caption.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class SwingOspPlayerScreen extends ConsumerStatefulWidget {
  const SwingOspPlayerScreen({super.key, required this.post, this.band});
  final Post post;
  final SwingOspBand? band;

  @override
  ConsumerState<SwingOspPlayerScreen> createState() => _SwingOspPlayerScreenState();
}

class _SwingOspPlayerScreenState extends ConsumerState<SwingOspPlayerScreen> with SingleTickerProviderStateMixin {
  SwingOspBand? _band;
  OspRuntime? _rt;
  VideoPlayerController? _video;
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  var _failed = false;
  late final List<Uri> _links = ospPostLinks(widget.post);

  MediaItem get _stage => widget.post.media.first;
  bool get _isVideo => _stage.type == MediaType.video || _stage.type == MediaType.gif;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((now) {
      final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 0.1);
      _last = now;
      _rt?.tick(dt);
    })
      ..start();
    unawaited(_load());
  }

  Future<void> _load() async {
    var band = widget.band;
    if (band == null && _isVideo) band = await ospBandFromVideo(_stage);
    if (band == null) {
      final url = ospBandImageUrl(_stage);
      if (url != null) band = await ref.read(swingOspBandProvider(url.toString()).future);
    }
    if (!mounted) return;
    if (band == null) {
      setState(() => _failed = true);
      return;
    }
    if (_isVideo) {
      final c = VideoPlayerController.networkUrl(_stage.url);
      _video = c;
      unawaited(c.initialize().then((_) async {
        await c.setLooping(band!.scene.loopStage);
        await c.play();
        if (mounted) setState(() {});
      }).catchError((Object e) => debugPrint('swing osp: video: $e')));
    }
    final rt = OspRuntime(band.scene, aspect: band.stageAspect, onExternal: _external);
    setState(() {
      _band = band;
      _rt = rt;
    });
    rt.start();
  }

  Future<void> _external(OspAction act) async {
    final n = act.args.isEmpty ? 0 : act.args[0];
    switch (act.op) {
      case OspOp.openLink || OspOp.openSwing:
        if (n < _links.length) await openLinkFromPost(context, _links[n]);
      case OspOp.openThread:
        final thread = await ref.read(swingOspThreadProvider(widget.post).future);
        if (!mounted || n >= thread.length) return;
        Navigator.of(context).pop();
        context.pushPost(thread[n]);
      case OspOp.vote:
        await _vote(n);
      case OspOp.play:
        await _video?.play();
      case OspOp.pause:
        await _video?.pause();
      case OspOp.focus:
        if (n >= (_band?.scene.objects.length ?? 0)) return;
        await showDialog<void>(
          context: context,
          barrierColor: Colors.black87,
          builder: (ctx) => GestureDetector(
            onTap: () => Navigator.of(ctx).pop(),
            child: Center(child: SizedBox.square(dimension: math.min(MediaQuery.sizeOf(ctx).shortestSide * 0.9, 640), child: OspThumb(post: widget.post, source: _band!.scene.objects[n].source, links: _links))),
          ),
        );
      default:
        break;
    }
  }

  Future<void> _vote(int choice) async {
    final post = widget.post;
    final poll = post.poll;
    final session = ref.read(sessionForAccountProvider(post.account.key));
    if (poll == null || session == null || choice >= poll.options.length || !poll.canVote) return;
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(l.swingOspVoteConfirm(poll.options[choice].text)),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(l.swingOspCancel)),
          TextButton(key: const ValueKey('swingOsp.vote.ok'), onPressed: () => Navigator.of(ctx).pop(true), child: Text(l.swingOspVote)),
        ],
      ),
    );
    if (ok == true && mounted) await sendPollVote(ref, context, session, post, {choice});
  }

  @override
  void dispose() {
    _ticker.dispose();
    _rt?.dispose();
    _video?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final band = _band, rt = _rt;
    return Scaffold(
      key: const ValueKey('swingOsp.player'),
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(children: [
          Positioned.fill(
            child: band == null || rt == null
                ? Center(child: _failed ? Text(l.swingOspUnreadable, style: const TextStyle(color: Colors.white70)) : const CircularProgressIndicator())
                : Center(
                    child: AspectRatio(
                      aspectRatio: band.stageAspect,
                      child: LayoutBuilder(builder: (context, c) => _StageView(post: widget.post, band: band, rt: rt, video: _video, links: _links, width: c.maxWidth)),
                    ),
                  ),
          ),
          Positioned(
            top: 4,
            left: 4,
            right: 4,
            child: Row(children: [
              IconButton(key: const ValueKey('swingOsp.close'), tooltip: l.swingOspClose, icon: const Icon(Icons.close, color: Colors.white), onPressed: () => Navigator.of(context).pop()),
              RasqUserAvatar(user: widget.post.author, size: 28),
              const SizedBox(width: 8),
              Expanded(child: Text(widget.post.author.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600))),
              const Text('📡Swing OSP', style: TextStyle(color: Colors.white70, fontSize: 12)),
              const SizedBox(width: 8),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// 舞台(帯を切り落とした 1 枚目)と、その上の置くもの・制御点・軌道。
class _StageView extends StatelessWidget {
  const _StageView({required this.post, required this.band, required this.rt, required this.video, required this.links, required this.width});
  final Post post;
  final SwingOspBand band;
  final OspRuntime rt;
  final VideoPlayerController? video;
  final List<Uri> links;
  final double width;

  @override
  Widget build(BuildContext context) {
    final stage = post.media.first;
    // 帯を含む画像を幅いっぱいに置き、舞台の高さで切る。
    final fullH = width / band.stageFraction / band.stageAspect;
    final v = video;
    final media = v != null && v.value.isInitialized
        ? VideoPlayer(v)
        : Image(image: rasqMediaImage(context, ospBandImageUrl(stage) ?? stage.url, decodeWidth: 1280), fit: BoxFit.fill, errorBuilder: (_, _, _) => const ColoredBox(color: Colors.black));
    return ClipRect(
      child: Stack(clipBehavior: Clip.hardEdge, children: [
        Positioned(left: 0, top: 0, width: width, height: fullH, child: media),
        Positioned.fill(
          child: ListenableBuilder(
            listenable: rt,
            builder: (context, _) => Stack(clipBehavior: Clip.none, children: [
              Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _GuidePainter(rt, width)))),
              for (var i = 0; i < rt.objects.length; i++)
                if (rt.objects[i].visible) _object(context, i),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _object(BuildContext context, int i) {
    final o = rt.objects[i];
    final size = o.spec.sizeFraction * width;
    return Positioned(
      key: ValueKey('swingOsp.object.$i'),
      left: o.position.dx * width - size / 2,
      top: o.position.dy * width - size / 2,
      width: size,
      height: size,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => rt.tap(i),
        onPanStart: rt.canDrag(i) ? (_) => rt.dragStart(i) : null,
        onPanUpdate: rt.canDrag(i) ? (d) => rt.dragUpdate(i, d.delta / width) : null,
        onPanEnd: rt.canDrag(i) ? (_) => rt.dragEnd(i) : null,
        child: Transform.rotate(angle: o.angle, child: OspThumb(post: post, source: o.spec.source, links: links)),
      ),
    );
  }
}

/// 動かせるものが乗っている軌道を薄く、見える制御点を丸で。
class _GuidePainter extends CustomPainter {
  _GuidePainter(this.rt, this.width);
  final OspRuntime rt;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = Colors.white.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final used = {for (final o in rt.objects) if (o.visible && o.spec.swipe != OspSwipe.fixed) o.path};
    for (var p = 0; p < rt.paths.length; p++) {
      if (!rt.pathActive[p] || !used.contains(p + 1)) continue;
      final pts = rt.paths[p].points;
      final path = Path()..moveTo(pts.first.dx * width, pts.first.dy * width);
      for (final q in pts.skip(1)) {
        path.lineTo(q.dx * width, q.dy * width);
      }
      canvas.drawPath(path, line);
    }
    final dot = Paint()
      ..color = Colors.white.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (var c = 0; c < rt.scene.controls.length; c++) {
      if (!rt.controlActive[c] || !rt.scene.controls[c].visible) continue;
      canvas.drawCircle(rt.controlPosition(c) * width, rt.scene.controls[c].radiusFraction * width, dot);
    }
  }

  @override
  bool shouldRepaint(_GuidePainter old) => true;
}

/// 置くもののサムネイル(元: 添付 / 投票の選択肢 / リンク / スレッド / 作者の別の Swing)。正方形・角丸。
class OspThumb extends ConsumerWidget {
  const OspThumb({super.key, required this.post, required this.source, required this.links});
  final Post post;
  final OspSource source;
  final List<Uri> links;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final i = source.index;
    Widget image(Uri url) => Image(image: rasqMediaImage(context, url, decodeWidth: 512), fit: BoxFit.cover, errorBuilder: (_, _, _) => _card(context, Icons.broken_image_outlined, null));
    Uri? thumbOf(MediaItem m) => m.type == MediaType.image ? m.url : m.thumbnailUrl;
    final Widget child;
    switch (source.kind) {
      case OspSourceKind.attachment:
        final m = i < post.media.length ? post.media[i] : null;
        final u = m == null ? null : thumbOf(m);
        child = u == null ? _card(context, Icons.image_not_supported_outlined, null) : image(u);
      case OspSourceKind.poll:
        final poll = post.poll;
        if (poll == null) {
          child = _card(context, Icons.poll_outlined, null);
        } else if (i == OspSource.pollAll || i >= poll.options.length) {
          child = _card(context, Icons.poll_outlined, poll.options.map((o) => o.text).join(' / '));
        } else {
          final mi = watchPollMediaAssignment(ref, post)[i];
          final u = mi == null || mi >= post.media.length ? null : thumbOf(post.media[mi]);
          child = Stack(fit: StackFit.expand, children: [
            u == null ? _card(context, Icons.how_to_vote_outlined, poll.options[i].text) : image(u),
            if (u != null) Align(alignment: Alignment.bottomCenter, child: _label(poll.options[i].text)),
          ]);
        }
      case OspSourceKind.link || OspSourceKind.swing:
        final url = i < links.length ? links[i] : null;
        final meta = url == null ? null : ref.watch(publicPageMetaProvider(url)).value;
        child = Stack(fit: StackFit.expand, children: [
          meta?.image != null ? image(meta!.image!) : _card(context, Icons.link, meta?.title ?? url?.host),
          if (source.kind == OspSourceKind.swing) const Center(child: Icon(Icons.play_circle_outline, color: Colors.white, size: 36)),
        ]);
      case OspSourceKind.thread:
        final thread = ref.watch(swingOspThreadProvider(post)).value;
        final p = thread == null || i >= thread.length ? null : thread[i];
        final u = p == null || p.media.isEmpty ? null : thumbOf(p.media.first);
        child = u != null ? image(u) : _card(context, Icons.forum_outlined, p?.body);
    }
    return DecoratedBox(
      key: ValueKey('swingOsp.thumb.${source.kind.name}.$i'),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 6)],
      ),
      child: ClipRRect(borderRadius: BorderRadius.circular(10), child: child),
    );
  }

  static Widget _label(String text) => Container(
        width: double.infinity,
        color: Colors.black54,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 11)),
      );

  static Widget _card(BuildContext context, IconData icon, String? text) {
    final scheme = Theme.of(context).colorScheme;
    return ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, color: scheme.onSurfaceVariant),
          if (text != null && text.isNotEmpty)
            Flexible(child: Text(text, maxLines: 3, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: RasqTypography.caption)),
        ]),
      ),
    );
  }
}
