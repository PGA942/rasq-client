import 'package:flutter/material.dart';
import 'package:rasq_design/rasq_design.dart';

const actionBarTileSize = 56.0;
const actionOrderDragDelay = Duration(milliseconds: 200);

/// [gap] is the insertion slot in the order before removing [id].
bool moveActionToGap(List<String> order, String id, int gap) {
  final from = order.indexOf(id);
  if (from < 0) return false;
  final to = (gap > from ? gap - 1 : gap).clamp(0, order.length - 1);
  order.insert(to, order.removeAt(from));
  return true;
}

class ActionOrderTileFace extends StatelessWidget {
  const ActionOrderTileFace({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: actionBarTileSize,
    height: actionBarTileSize,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(RasqSizes.radiusMd),
    ),
    alignment: Alignment.center,
    child: child,
  );
}

class ActionOrderGap extends StatelessWidget {
  const ActionOrderGap({
    super.key,
    required this.dragging,
    required this.accepts,
    required this.onDrop,
  });

  final bool dragging;
  final bool Function(String) accepts;
  final ValueChanged<String> onDrop;

  @override
  Widget build(BuildContext context) => DragTarget<String>(
    onWillAcceptWithDetails: (details) => accepts(details.data),
    onAcceptWithDetails: (details) => onDrop(details.data),
    builder: (_, candidates, _) => AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      width: dragging ? (candidates.isNotEmpty ? 28 : 18) : 6,
      height: actionBarTileSize + 12,
      alignment: Alignment.center,
      child: candidates.isEmpty
          ? null
          : Container(
              width: 3,
              height: actionBarTileSize,
              decoration: BoxDecoration(
                color: RasqColors.accent,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
    ),
  );
}
