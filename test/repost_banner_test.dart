import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';

/// D-907: 「🔁 ○○さんがリノートしました」の行は押すとリノートした人へ、長押しで報告などのメニュー。
void main() {
  testWidgets('リノートの行のタップと長押し', (tester) async {
    const acc = AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'tester');
    const author = UserSummary(id: 'a', account: acc, displayName: '書いた人');
    const renoter = UserSummary(id: 'r', account: acc, displayName: 'リノートした人');
    var taps = 0;
    Rect? held;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: RasqPostTile(author: author, createdAt: DateTime(2026, 12, 13), content: const Text('本文'), repostedBy: renoter, onRepostedByTap: () => taps++, onRepostedByLongPress: (r) => held = r),
      ),
    ));
    await tester.pumpAndSettle();
    final row = find.byKey(const ValueKey('postTile.repostedBy'));
    expect(row, findsOneWidget);
    await tester.tap(row);
    expect(taps, 1);
    await tester.longPress(row);
    expect(held, isNotNull);
  });
}
