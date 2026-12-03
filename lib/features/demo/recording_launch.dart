import 'package:flutter/widgets.dart';

class RecordingLaunch extends InheritedWidget {
  const RecordingLaunch({super.key, required this.start, required super.child});

  final Future<void> Function(BuildContext) start;

  static RecordingLaunch? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RecordingLaunch>();

  @override
  bool updateShouldNotify(RecordingLaunch oldWidget) =>
      start != oldWidget.start;
}
