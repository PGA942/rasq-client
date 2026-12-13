import 'package:flutter/widgets.dart';

/// 画面に出たら 1 度だけ [onSeen] を呼ぶ (D-908: 通知のタイルを、画面に出た順に既読にする)。
///
/// 一覧はスクロールの外側も少し前もって作る(cacheExtent)ので、「作られた」では足りない。囲むスクロールの見えている範囲と
/// 自分の矩形を比べて、[fraction] 以上が入ったら見たとする。スクロールのたびと、描いた直後に確かめる。
class SeenOnScreen extends StatefulWidget {
  const SeenOnScreen({super.key, required this.onSeen, required this.child, this.enabled = true, this.fraction = 0.6});

  final VoidCallback onSeen;
  final Widget child;

  /// false = 見張らない(既読の通知)。
  final bool enabled;
  final double fraction;

  @override
  State<SeenOnScreen> createState() => _SeenOnScreenState();
}

class _SeenOnScreenState extends State<SeenOnScreen> {
  ScrollPosition? _position;
  bool _done = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = Scrollable.maybeOf(context)?.position;
    if (next != _position) {
      _position?.removeListener(_check);
      _position = next;
      _position?.addListener(_check);
    }
    _schedule();
  }

  @override
  void didUpdateWidget(SeenOnScreen old) {
    super.didUpdateWidget(old);
    if (widget.enabled && !old.enabled) _done = false;
    _schedule();
  }

  void _schedule() {
    if (!widget.enabled || _done) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  void _check() {
    if (!mounted || _done || !widget.enabled) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize || box.size.isEmpty) return;
    final scrollable = Scrollable.maybeOf(context);
    final viewport = scrollable?.context.findRenderObject();
    final Rect visible;
    if (viewport is RenderBox && viewport.attached && viewport.hasSize) {
      visible = viewport.localToGlobal(Offset.zero) & viewport.size;
    } else {
      final view = View.maybeOf(context);
      if (view == null) return;
      visible = Offset.zero & (view.physicalSize / view.devicePixelRatio);
    }
    final rect = box.localToGlobal(Offset.zero) & box.size;
    final shown = rect.intersect(visible);
    if (shown.isEmpty || shown.height <= 0 || shown.width <= 0) return;
    // 背の高いタイルは、見えている範囲の大半を占めていれば見たとする。
    final need = (rect.height * widget.fraction).clamp(0.0, visible.height * widget.fraction);
    if (shown.height < need) return;
    _done = true;
    widget.onSeen();
  }

  @override
  void dispose() {
    _position?.removeListener(_check);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
