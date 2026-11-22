import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/backend/rasq_account_page_api.dart';
import 'package:rasq_client/features/swing/swing_bar.dart';
import 'package:rasq_design/rasq_design.dart';

/// 作者情報の無い投稿へ Swing で返信しても、返信先のアイコンが壊れない (D-655)。
void main() {
  for (final (name, author) in [
    ('作者が無い', null),
    ('名前もハンドルも空', const RasqPostAuthor(id: 'a', handle: '', displayName: '')),
  ]) {
    testWidgets('返信先のタイル: $name', (tester) async {
      await tester.pumpWidget(ProviderScope(
        child: MaterialApp(
          theme: RasqTheme.light(),
          home: Scaffold(body: SwingReplyTargetPostTile(post: RasqAccountPost(id: 'r', body: '本文', author: author))),
        ),
      ));
      expect(tester.takeException(), isNull);
      expect(find.descendant(of: find.byType(RasqAvatar), matching: find.text('?')), findsOneWidget);
    });
  }
}
