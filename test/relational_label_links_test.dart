import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rasq_client/app/navigation.dart';
import 'package:rasq_client/features/relational/relational_event_screen.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// D-972: 関連 TL の青い文字(共通の話題)を押すと、その言葉で検索(#タグは # を外して)。
void main() {
  testWidgets('青い文字を押すと検索の画面へ', (tester) async {
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, _) => const Scaffold(body: RelationalLabelLinks(labels: ['#打上会', '月見'], spacing: 6, style: TextStyle()))),
      GoRoute(path: '/trend/:tag', builder: (_, s) => Scaffold(body: Text('trend:${s.pathParameters['tag']}'))),
    ]);
    await tester.pumpWidget(ProviderScope(child: MaterialApp.router(theme: RasqTheme.light(), routerConfig: router)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('relational.label.#打上会')));
    await tester.pumpAndSettle();
    expect(find.text('trend:打上会'), findsOneWidget);
    expect(lastOpenedTrend.value?.tag, '打上会');
  });
}
