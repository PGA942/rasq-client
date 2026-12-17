import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/fow_menu.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

/// D-659: 選択肢は、見出しの無い・ボタンに付く FOW。
void main() {
  Future<void> pump(WidgetTester tester, Widget child) async {
    final manager = OverlayManager();
    await tester.pumpWidget(ProviderScope(
      overrides: [overlayManagerProvider.overrideWithValue(manager)],
      child: MaterialApp(theme: RasqTheme.light(), home: OverlayHost(manager: manager, child: Scaffold(body: Padding(padding: const EdgeInsets.all(40), child: child)))),
    ));
  }

  testWidgets('FowSelect: ボタンの下に FOW の見た目で出て、選ぶと閉じる', (tester) async {
    var value = 'a';
    await pump(tester, Align(alignment: Alignment.topLeft, child: FowSelect<String>(id: 't', value: value, items: const [('a', 'ひとつ'), ('b', 'ふたつ')], onChanged: (v) => value = v)));
    final button = tester.getRect(find.byType(FowSelect<String>));
    await tester.tap(find.byType(FowSelect<String>));
    await tester.pumpAndSettle();
    // D-974: ボタンにつながった FOW(アクションボタンの並び)。
    final menu = find.byType(TetheredPanel);
    expect(menu, findsOneWidget);
    expect(find.byKey(const ValueKey('t.menu')), findsOneWidget);
    final tether = tester.widget<TetheredPanel>(menu);
    expect(tether.anchor, button);
    final panel = tester.getRect(find.descendant(of: menu, matching: find.byKey(kTetherPanelKey)));
    expect(panel.top, inInclusiveRange(button.center.dy, button.bottom));
    final face = find.descendant(of: menu, matching: find.byIcon(Icons.keyboard_arrow_down));
    expect(face, findsOneWidget);
    expect(button.contains(tester.getCenter(face)), isTrue);
    expect(find.descendant(of: menu, matching: find.byType(TextButton)), findsNothing, reason: '見出し(キャンセル / 決定)は無い');
    await tester.tap(find.text('ふたつ'));
    await tester.pumpAndSettle();
    expect(value, 'b');
    expect(menu, findsNothing);
  });

  testWidgets('アイコンのボタンは、つながった形', (tester) async {
    await pump(
      tester,
      Align(
        alignment: Alignment.topLeft,
        child: Builder(
          builder: (context) => IconButton(icon: const Icon(Icons.more_horiz), onPressed: () => showFowMenu<int>(context, id: 'i', items: [const RasqDropdownItem('開く', 0)], tetherIcon: const Icon(Icons.more_horiz))),
        ),
      ),
    );
    await tester.tap(find.byType(IconButton));
    await tester.pumpAndSettle();
    expect(find.byType(TetheredPanel), findsOneWidget);
    expect(find.byKey(const ValueKey('dropdown.i.0')), findsOneWidget);
  });
}
