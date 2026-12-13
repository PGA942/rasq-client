import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:is_app_windowed/is_app_windowed.dart';
import 'package:rasq_client/shell/window_controls.dart';

/// D-909: iPad の窓の 🚥 に重なる左上の部品だけ、右(レールは下)へずらす。
void main() {
  tearDown(() => RasqWindowControls.debugIsIos = null);

  Widget app({required bool windowed, required Widget child}) => MaterialApp(home: IsAppWindowed(isWindowed: windowed, child: Scaffold(body: child)));

  testWidgets('窓のとき、左上の部品は右へ。左上でない部品はそのまま', (tester) async {
    RasqWindowControls.debugIsIos = true;
    await tester.pumpWidget(app(
      windowed: true,
      child: Stack(children: [
        const Positioned(left: 0, top: 0, child: AvoidWindowControls(child: SizedBox(key: ValueKey('a'), width: 40, height: 40))),
        const Positioned(left: 300, top: 0, child: AvoidWindowControls(child: SizedBox(key: ValueKey('b'), width: 40, height: 40))),
        const Positioned(left: 0, top: 0, bottom: 0, child: AvoidWindowControls(axis: Axis.vertical, child: SizedBox(key: ValueKey('c'), width: 20, height: 40))),
      ]),
    ));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byKey(const ValueKey('a'))).dx, RasqWindowControls.width);
    expect(tester.getTopLeft(find.byKey(const ValueKey('b'))).dx, 300);
    expect(tester.getTopLeft(find.byKey(const ValueKey('c'))).dy, RasqWindowControls.height);
    // 何度描き直しても、ずらしたままで揺れない。
    await tester.pump();
    await tester.pump();
    expect(tester.getTopLeft(find.byKey(const ValueKey('a'))).dx, RasqWindowControls.width);
  });

  testWidgets('全画面 / iOS 以外ではずらさない', (tester) async {
    RasqWindowControls.debugIsIos = true;
    await tester.pumpWidget(app(windowed: false, child: const Align(alignment: Alignment.topLeft, child: AvoidWindowControls(child: SizedBox(key: ValueKey('a'), width: 40, height: 40)))));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byKey(const ValueKey('a'))).dx, 0);
    RasqWindowControls.debugIsIos = false;
    await tester.pumpWidget(app(windowed: true, child: const Align(alignment: Alignment.topLeft, child: AvoidWindowControls(child: SizedBox(key: ValueKey('a'), width: 40, height: 40)))));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byKey(const ValueKey('a'))).dx, 0);
  });
}
