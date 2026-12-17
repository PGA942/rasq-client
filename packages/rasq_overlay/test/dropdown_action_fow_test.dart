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
  });
}
