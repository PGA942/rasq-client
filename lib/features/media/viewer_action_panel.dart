import 'package:flutter/material.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

const viewerFowCollapsedFactor = 0.2;
const viewerFowExpandedFactor = 0.7;
const viewerFowMaxWidth = 600.0;

FowSpec viewerActionPanelSpec({
  double initial = viewerFowCollapsedFactor,
  double expanded = viewerFowExpandedFactor,
  double maximum = 0.92,
  ThemeData Function(BuildContext)? theme,
  int column = 0,
  String? title,
  String? cancelText,
}) => FowSpec(
  initialHeightFactor: initial,
  minHeightFactor: 0.08,
  maxHeightFactor: maximum,
  heightStops: [viewerFowCollapsedFactor, expanded],
  freeAboveStops: true,
  maxWidth: viewerFowMaxWidth,
  theme: theme,
  columnIndex: column,
  title: title,
  cancelText: cancelText,
);

/// The action bar and optional controls above inline content in a viewer FOW.
class ViewerActionPanelTop extends StatelessWidget {
  const ViewerActionPanelTop({super.key, this.actionBar, this.controls});

  final Widget? actionBar;
  final Widget? controls;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ?actionBar,
      if (controls != null)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.sm),
          child: controls,
        ),
      Divider(height: 1, color: Theme.of(context).colorScheme.outlineVariant),
    ],
  );
}
