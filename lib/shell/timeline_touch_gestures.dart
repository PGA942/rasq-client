import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Adds touch chords to a timeline while leaving single-pointer gestures to
/// its existing controls. A three-finger drag takes precedence over pinch.
class TimelineTouchGestures extends StatefulWidget {
  const TimelineTouchGestures({
    super.key,
    required this.child,
    required this.onActivityChanged,
    this.onPinch,
    required this.onMoveStart,
    required this.onMoveUpdate,
    required this.onMoveEnd,
  });

  final Widget child;
  final ValueChanged<bool> onActivityChanged;
  final void Function(double scale, Offset localFocalPoint)? onPinch;
  final VoidCallback onMoveStart;
  final ValueChanged<Offset> onMoveUpdate;
  final ValueChanged<bool> onMoveEnd;

  @override
  State<TimelineTouchGestures> createState() => _TimelineTouchGesturesState();
}

class _TimelineTouchGesturesState extends State<TimelineTouchGestures> {
  final _points = <int, Offset>{};
  double? _span;
  Offset? _moveOrigin;
  bool _chord = false;
  bool _moved = false;

  Offset get _center => _points.values.take(3).reduce((a, b) => a + b) / 3;

  double get _distance {
    final points = _points.values;
    return (points.first - points.elementAt(1)).distance;
  }

  void _down(PointerDownEvent event) {
    if (event.kind != PointerDeviceKind.touch) return;
    _points[event.pointer] = event.localPosition;
    if (_points.length == 2 && !_chord) {
      _chord = true;
      if (widget.onPinch != null) _span = _distance;
      widget.onActivityChanged(true);
    }
    if (_points.length == 3 && !_moved) {
      if (!_chord) {
        _chord = true;
        widget.onActivityChanged(true);
      }
      _moved = true;
      _moveOrigin = _center;
      widget.onMoveStart();
    }
  }

  void _move(PointerMoveEvent event) {
    if (!_points.containsKey(event.pointer)) return;
    _points[event.pointer] = event.localPosition;
    final origin = _moveOrigin;
    if (origin != null) {
      widget.onMoveUpdate(_center - origin);
    } else if (!_moved && widget.onPinch != null && _points.length == 2) {
      final span = _span;
      final next = _distance;
      if (span != null && span > 1 && next > 1) {
        widget.onPinch?.call(
          next / span,
          (_points.values.first + _points.values.last) / 2,
        );
      }
      _span = next;
    }
  }

  void _finish(PointerEvent event, {bool canceled = false}) {
    final participated = _points.keys.take(3).contains(event.pointer);
    if (_points.remove(event.pointer) == null) return;
    if (_moveOrigin != null && participated) {
      _moveOrigin = null;
      widget.onMoveEnd(canceled);
    }
    _span = null;
    if (_points.isNotEmpty || !_chord) return;
    _chord = false;
    _moved = false;
    // Give the existing gesture recognizers the last pointer-up first.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_chord) widget.onActivityChanged(false);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: _down,
    onPointerMove: _move,
    onPointerUp: _finish,
    onPointerCancel: (event) => _finish(event, canceled: true),
    child: widget.child,
  );
}
