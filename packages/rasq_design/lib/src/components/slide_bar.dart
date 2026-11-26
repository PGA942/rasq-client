import 'package:flutter/material.dart';

/// TL などの右端の、つまんで動かせるバー (D-651)。スクロールすると出て、しばらくすると消える。
/// つまみを引くと一気に動ける。高さの違う行は読むまで分からないので、つまみの長さと位置は目安(読むにつれて動く)。
class RasqSlideBar extends StatelessWidget {
  const RasqSlideBar({super.key, this.controller, this.automatic = false, required this.child});

  /// null = 近くの [PrimaryScrollController](NestedScrollView の中のタブのリストなど、自分の controller を持てないもの)。
  final ScrollController? controller;
  final Widget child;
  final bool automatic;

  @override
  Widget build(BuildContext context) => RawScrollbar(
        controller: controller,
        interactive: true,
        thickness: 6,
        radius: const Radius.circular(3),
        minThumbLength: 56,
        crossAxisMargin: 2,
        pressDuration: Duration.zero,
        timeToFade: const Duration(milliseconds: 1500),
        thumbColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.7),
        // デスクトップが自動で付けるバーと二重にしない。
        child: automatic ? child : ScrollConfiguration(behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false), child: child),
      );
}

/// Give each vertical scrollable its own thumb, including lists on pushed pages.
class RasqPaneScrollBehavior extends MaterialScrollBehavior {
  const RasqPaneScrollBehavior();

  @override
  Widget buildScrollbar(BuildContext context, Widget child, ScrollableDetails details) {
    if (axisDirectionToAxis(details.direction) != Axis.vertical) return super.buildScrollbar(context, child, details);
    // Nested tab pages can share a PrimaryScrollController. Each thumb must
    // drive only the position owned by the Scrollable that requested it.
    final position = details.controller?.positions.where((p) => identical(p.context.storageContext, context)).firstOrNull;
    return position == null ? child : _PaneThumb(position: position, child: child);
  }
}

class _PaneThumb extends StatefulWidget {
  const _PaneThumb({required this.position, required this.child});
  final ScrollPosition position;
  final Widget child;
  @override
  State<_PaneThumb> createState() => _PaneThumbState();
}

class _PaneThumbState extends State<_PaneThumb> {
  final _thumb = ScrollController();

  @override
  void initState() {
    super.initState();
    _thumb.attach(widget.position);
  }

  @override
  void didUpdateWidget(_PaneThumb old) {
    super.didUpdateWidget(old);
    if (old.position != widget.position) {
      _thumb.detach(old.position);
      _thumb.attach(widget.position);
    }
  }

  @override
  void dispose() {
    _thumb.detach(widget.position);
    _thumb.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RasqSlideBar(controller: _thumb, automatic: true, child: widget.child);
}
