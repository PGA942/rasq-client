import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

/// D-974: ドロップダウンのメニューは、ボタンにつながった「アクションボタン付きの FOW」。
void main() {
  Future<OverlayManager> pump(WidgetTester tester) async {
    final m = OverlayManager();
    await tester.pumpWidget(MaterialApp(home: OverlayHost(manager: m, child: const Scaffold(body: Text('content')))));
    return m;
  }

  const anchor = Rect.fromLTWH(40, 60, 32, 32);

  testWidgets('FOW の層に、四角いアクションボタン(アイコン・チェック・押せない項目)で出て、押すと閉じて値を返す', (tester) async {
    final m = await pump(tester);
    String? picked = 'unset';
    m.showDropdown<String>(id: 'menu', anchor: anchor, items: const [
      RasqDropdownItem('コピー', 'copy', icon: Icons.copy),
      RasqDropdownItem('いまの', 'now', checked: true),
      RasqDropdownItem('押せない', 'off', enabled: false),
    ]).then((v) => picked = v);
    await tester.pumpAndSettle();
    expect(m.entries.single.layer, OverlayLayer.fow);
    expect(find.byType(TetheredPanel), findsOneWidget, reason: 'ボタンにつながった形');
    expect(find.byKey(const ValueKey('menu.menu')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('dropdown.menu.0')), matching: find.byIcon(Icons.copy)), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('dropdown.menu.1')), matching: find.byIcon(Icons.check)), findsOneWidget);
    expect(tester.widget<InkWell>(find.byKey(const ValueKey('dropdown.menu.2'))).onTap, isNull);
    // 3 つが横に並ぶ(アクションボタンの段)。
    expect(tester.getTopLeft(find.byKey(const ValueKey('dropdown.menu.0'))).dy, tester.getTopLeft(find.byKey(const ValueKey('dropdown.menu.2'))).dy);
    await tester.tap(find.text('コピー'));
    await tester.pumpAndSettle();
    expect(picked, 'copy');
    expect(m.entries, isEmpty);
  });

  testWidgets('右カラムに収まり、他の FOW の上を押してもメニューだけ閉じる', (tester) async {
    final m = OverlayManager();
    var parentTaps = 0;
    await tester.pumpWidget(MaterialApp(home: OverlayHost(
      manager: m,
      fowColumns: (_) => const [FowColumnSlot(x: 0, width: 480), FowColumnSlot(x: 480, width: 320)],
      child: const Scaffold(),
    )));
    m.showFow<void>(id: 'parent', builder: (_, _) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => parentTaps++,
      child: const SizedBox.expand(),
    ));
    await tester.pumpAndSettle();
    final result = m.showDropdown<int>(
      id: 'menu',
      ownerId: 'parent',
      anchor: const Rect.fromLTWH(484, 55, 32, 32),
      items: const [RasqDropdownItem('項目', 1)],
    );
    await tester.pumpAndSettle();
    final panel = tester.getRect(find.byKey(kTetherPanelKey));
    expect(panel.left, greaterThanOrEqualTo(480));
    expect(panel.right, lessThanOrEqualTo(800));
    await tester.tapAt(panel.centerRight - const Offset(15, 0));
    await tester.pumpAndSettle();
    expect(m.contains('menu'), isTrue, reason: 'パネル内の余白');
    await tester.tapAt(const Offset(80, 550));
    await tester.pumpAndSettle();
    expect(m.contains('menu'), isFalse);
    expect(await result, isNull);
    expect(m.contains('parent'), isTrue);
    expect(parentTaps, 0);
  });

  testWidgets('メニューは一度に 1 つ。外から close(result:) で渡した値も返す', (tester) async {
    final m = await pump(tester);
    String? first = 'unset';
    m.showDropdown<String>(id: 'a', anchor: anchor, items: const [RasqDropdownItem('A', 'a')]).then((v) => first = v);
    await tester.pumpAndSettle();
    (String,)? second;
    m.showDropdown<(String,)>(id: 'b', anchor: anchor, items: const [RasqDropdownItem('B', ('b',))]).then((v) => second = v);
    await tester.pumpAndSettle();
    expect(first, isNull, reason: '前のメニューは閉じた');
    expect(m.contains('a'), isFalse);
    m.close('b', result: ('x',));
    await tester.pumpAndSettle();
    expect(second, ('x',));
  });

  testWidgets('ボトムシートの上から開いたときは、ドロップダウンの層に同じアクションボタンで', (tester) async {
    final m = await pump(tester);
    m.show(RasqOverlayEntry(id: 'sheet', layer: OverlayLayer.bottomSheet, builder: (_, _) => const SizedBox(height: 200)));
    await tester.pumpAndSettle();
    m.showDropdown<String>(id: 'menu', anchor: anchor, ownerId: 'sheet', items: const [RasqDropdownItem('コピー', 'copy')]);
    await tester.pumpAndSettle();
    expect(m.entries.where((e) => e.id == 'menu').single.layer, OverlayLayer.dropdown);
    expect(find.byKey(const ValueKey('dropdown.menu.0')), findsOneWidget);
    await tester.tapAt(const Offset(750, 350));
    await tester.pumpAndSettle();
    expect(m.contains('menu'), isFalse);
    expect(m.contains('sheet'), isTrue);
  });
}
