import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Bring a settings control into its page's scroll viewport, clear of the
/// header and navigation footer. Some controls are built only while nearby.
Future<void> revealSettingsControl(
  WidgetTester tester,
  Type page,
  Finder control, {
  double delta = 180,
}) async {
  if (control.hitTestable().evaluate().isNotEmpty) return;
  if (control.evaluate().isEmpty) {
    final scrollable = find.descendant(
      of: find.byType(page),
      matching: find.byType(Scrollable),
    ).first;
    await tester.scrollUntilVisible(control, delta, scrollable: scrollable);
  }
  await Scrollable.ensureVisible(tester.element(control), alignment: 0.5);
  await tester.pumpAndSettle();
  expect(control.hitTestable(), findsOneWidget);
}
