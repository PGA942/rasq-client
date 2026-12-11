import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/rai/rai_providers.dart';
import 'package:rasq_client/features/rai/rai_reference.dart';
import 'package:rasq_client/features/rai/rai_widgets.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';

/// RAi の入力欄の下の案内の候補 (D-890)。
void main() {
  const ops = [
    RaiOperation(id: 'op.theme', index: 'テーマを変える', tags: ['色', 'ダーク']),
    RaiOperation(id: 'op.mute', index: 'ユーザーをミュートする', tags: ['ミュート']),
  ];

  testWidgets('打つと候補が出て、押すと案内、長押しで詳しく', (tester) async {
    RaiOperation? started;
    RaiOperation? details;
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 480,
              child: RaiBar(
                state: const RaiState(open: true, expanded: true),
                onToggleExpanded: () {},
                onMode: (_) {},
                onSubmit: (_) {},
                onClose: () {},
                onCandidates: (typed) => typed.isEmpty ? const [] : [for (final o in ops) if (o.index.contains(typed) || o.tags.any((t) => t.contains(typed))) o],
                onCandidate: (op) => started = op,
                onCandidateDetails: (op, _) => details = op,
              ),
            ),
          ),
        ),
      ),
    ));
    expect(find.byKey(const ValueKey('rai.candidates')), findsNothing, reason: '空なら出さない');
    await tester.enterText(find.byKey(const ValueKey('rai.input')), 'ミュート');
    await tester.pump();
    expect(find.byKey(const ValueKey('rai.candidate.op.mute')), findsOneWidget);
    expect(find.byKey(const ValueKey('rai.candidate.op.theme')), findsNothing);
    await tester.longPress(find.byKey(const ValueKey('rai.candidate.op.mute')));
    await tester.pump();
    expect(details?.id, 'op.mute');
    await tester.tap(find.byKey(const ValueKey('rai.candidate.op.mute')));
    await tester.pump();
    expect(started?.id, 'op.mute');
    expect(find.byKey(const ValueKey('rai.candidates')), findsNothing, reason: '押したら入力欄を空にする');
  });

  testWidgets('詳しい FOW の中身: 手順の流れ・関数のできること・関連する語', (tester) async {
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('ja'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: RaiCandidateDetails(
          op: ops.first,
          steps: const [RaiStep('設定を開きます', route: '/settings', label: '設定'), RaiStep('テーマを選びます')],
          functions: const ['テーマの色を変える'],
        ),
      ),
    ));
    expect(find.text('設定を開きます'), findsOneWidget);
    expect(find.text('2 手順'), findsOneWidget);
    expect(find.text('テーマの色を変える'), findsOneWidget);
    expect(find.text('ダーク'), findsOneWidget);
  });
}
